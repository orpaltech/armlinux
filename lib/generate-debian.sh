#!/bin/bash

########################################################################
# generate-debian.sh
#
# Description:	Image generation script for ORPALTECH ARMLINUX
#		build framework.
#
# Author:	Sergey Suloev <ssuloev@orpaltech.com>
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.
#
# Copyright (C) 2013-2026 ORPAL Technology, Inc.
#
########################################################################


# Are we running as root?
if [ "$(id -u)" -ne "0" ] ; then
  echo "error: script must be executed with root privileges!" >&2
  exit 1
fi

if [ -z "${CONFIG}" ] ; then
  echo "error: no config specified!" >&2
  exit 1
fi

LIBDIR=$(cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd)
PATCHDIR=$(realpath -s "${LIBDIR}/../patch")
ARMLINUX_CONF=${CONFIGDIR}/product/${CONFIG}.conf
WLAN_CONF=${LIBDIR}/../wlan

# IMPORTANT: Preserve variables that may be cleared by config
_BOARD_="${BOARD}"
_CLEAN_="${CLEAN}"

if [ ! -f ${ARMLINUX_CONF} ] ; then
  echo "error: config file not found!" >&2
  exit 1
fi
. ${ARMLINUX_CONF}

if [ -f ${WLAN_CONF} ] ; then
. ${WLAN_CONF}
fi

BOARD=${BOARD:="${_BOARD_}"}
BOARD_CONF=${LIBDIR}/boards/${BOARD}.conf
CLEAN=${CLEAN:="${_CLEAN_}"}
BASEDIR=${OUTPUTDIR:="${LIBDIR}/../output"}
EXTRADIR=${BUILD_EXTRA_DIR:="${BASEDIR}/extra"}

# aliases
VERSION=${PRODUCT_VERSION}

if [ -z "${BOARD}" ] ; then
  echo "error: board must be specified!" >&2
  exit 1
fi
if [ ! -f "${BOARD_CONF}" ] ; then
  echo "error: board ${BOARD} is not supported!" >&2
  exit 1
fi

if [ ! -d "${EXTRADIR}" ] ; then
  echo "error: directory '${EXTRADIR}' not found!" >&2
  exit 1
fi

# Check if scripts exist
if [ ! -r "${LIBDIR}/functions.sh" ] ; then
  echo "error: required script 'functions.sh' not found!" >&2
  exit 1
fi
if [ ! -r "${LIBDIR}/common.sh" ] ; then
  echo "error: required script 'common.sh' not found!" >&2
  exit 1
fi

# Source common functions
. ${LIBDIR}/common.sh
. ${LIBDIR}/functions.sh
. ${LIBDIR}/git-utils.sh

# Source board configuration
. ${BOARD_CONF}
. ${LIBDIR}/toolchains.sh

set_cross_compile

if is_false "${SUPPORT_ETHERNET}"; then
  ENABLE_ETHERNET="no"
fi
if is_false "${SUPPORT_WLAN}"; then
  ENABLE_WLAN="no"
fi

# Introduce settings
echo -n -e "\n#\n# Custom Settings\n#\n"
set -x

BOOTLOADER="${BOOTLOADER}"

DEBIAN_RELEASE="${DEBIAN_RELEASE}"

# Build directories
RELEASEDIR="${BASEDIR}/images/${DEBIAN_RELEASE}"
BUILDDIR="${RELEASEDIR}/build"

# Chroot directories
R="${BUILDDIR}/chroot"
ETC_DIR="${R}/etc"
LIB_DIR="${R}/lib"
USR_DIR="${R}/usr"

# General settings
HOST_NAME=${HOST_NAME:="${BOARD}-${DEBIAN_RELEASE}"}
PASSWORD=${PASSWORD:="armlinux"}
DEFLOCAL=${DEFLOCAL:="en_US.UTF-8"}
TIMEZONE=${TIMEZONE:="Europe/Moscow"}

# Keyboard settings
XKB_MODEL=${XKB_MODEL:=""}
XKB_LAYOUT=${XKB_LAYOUT:=""}
XKB_VARIANT=${XKB_VARIANT:=""}
XKB_OPTIONS=${XKB_OPTIONS:=""}

# Network settings (static)
NET_ADDRESS=${NET_ADDRESS:=""}
NET_GATEWAY=${NET_GATEWAY:=""}
NET_DNS_1=${NET_DNS_1:=""}
NET_DNS_2=${NET_DNS_2:=""}
NET_DNS_DOMAINS=${NET_DNS_DOMAINS:=""}
NET_NTP_1=${NET_NTP_1:=""}
NET_NTP_2=${NET_NTP_2:=""}

# APT settings
APT_PROXY=${APT_PROXY:=""}
APT_SERVER=${APT_SERVER:="deb.debian.org"}

# Features
ENABLE_CONSOLE=${ENABLE_CONSOLE:="yes"}
ENABLE_IPV6=${ENABLE_IPV6:="yes"}
ENABLE_SSHD=${ENABLE_SSHD:="yes"}
DEBIAN_NONFREE=${DEBIAN_NONFREE:="no"}
ENABLE_SOUND=${ENABLE_SOUND:="no"}
ENABLE_DBUS=${ENABLE_DBUS:="yes"}
ENABLE_X11=${ENABLE_X11:="no"}
ENABLE_RSYSLOG=${ENABLE_RSYSLOG:="yes"}
ENABLE_USER=${ENABLE_USER:="no"}
USER_NAME=${USER_NAME:="pi"}
ENABLE_ROOT=${ENABLE_ROOT:="yes"}
ENABLE_ROOT_SSH=${ENABLE_ROOT_SSH:="yes"}
ENABLE_WLAN=${ENABLE_WLAN:="no"}
ENABLE_BTH=${ENABLE_BTH:="no"}
ENABLE_DEVEL=${ENABLE_DEVEL:="yes"}

# Advanced settings
DEBIAN_MINBASE=${DEBIAN_MINBASE:="no"}
ENABLE_REDUCE=${ENABLE_REDUCE:="no"}
ENABLE_HARDNET=${ENABLE_HARDNET:="no"}
ENABLE_IPTABLES=${ENABLE_IPTABLES:="no"}
ENABLE_GDB=${ENABLE_GDB:="no"}
ENABLE_QT=${ENABLE_QT:="no"}

# Allows for installation of experimental/unstable Debian packages
DEBIAN_EXPERIMENTAL=${DEBIAN_EXPERIMENTAL:="no"}

DRM_DEBUG=${DRM_DEBUG:=""}

# Kernel installation settings
KERNEL_INSTALL_HEADERS=${KERNEL_INSTALL_HEADERS:="yes"}
KERNEL_INSTALL_SOURCE=${KERNEL_INSTALL_SOURCE:="no"}

# Reduce disk usage settings
REDUCE_APT=${REDUCE_APT:="y"}
REDUCE_DOC=${REDUCE_DOC:="y"}
REDUCE_MAN=${REDUCE_MAN:="y"}
REDUCE_BASH=${REDUCE_BASH:="n"}
REDUCE_HWDB=${REDUCE_HWDB:="y"}
REDUCE_LOCALE=${REDUCE_LOCALE:="y"}

SWAP_SIZE_MB=${SWAP_SIZE_MB:="200"}

# Chroot scripts directory
CHROOT_SCRIPTS=${CHROOT_SCRIPTS:=""}

set +x


display_alert "Selected platform:" "${BOARD_NAME} (SoC: ${SOC_NAME} [${KERNEL_ARCH}])" "info"

display_alert "Selected product:" "${CONFIG} ver ${PRODUCT_FULL_VER}" "info"


BOOTSTRAP_D="${LIBDIR}/bootstrap.d/debian"
FILES_D="${LIBDIR}/files/debian"
CUSTOM_D="${LIBDIR}/custom.d/debian"

# Check if ./bootstrap.d directory exists
if [ ! -d "${BOOTSTRAP_D}" ] ; then
  echo "error: 'bootstrap.d' required directory not found!" >&2
  exit 1
fi

# Check if ./files directory exists
if [ ! -d "${FILES_D}" ] ; then
  echo "error: 'files' required directory not found!" >&2
  exit 1
fi

########################################################################
# Make absolute path to output rootfs
BOOT_DIR="${R}${TARGET_BOOT_DIR}"

# Fail early: Is kernel ready?
if [ ! -e "${KERNEL_SOURCE_DIR}/arch/${KERNEL_ARCH}/boot/${KERNEL_IMAGE_FILE}" ] ; then
  echo "error: cannot proceed: Linux kernel must be precompiled" >&2
  exit 1
fi

# Fail early: Is u-boot ready?
if [ "${BOOTLOADER}" = uboot ] && [ ! -e "${UBOOT_SOURCE_DIR}/u-boot.bin" ] ; then
  echo "error: cannot proceed: U-Boot must be precompiled" >&2
  exit 1
fi

# Check if specified CHROOT_SCRIPTS directory exists
if [ -n "${CHROOT_SCRIPTS}" ] && [ ! -d "${CHROOT_SCRIPTS}" ] ; then
   echo "error: ${CHROOT_SCRIPTS} specified directory not found (CHROOT_SCRIPTS)!" >&2
   exit 1
fi

# Don't clobber an old build
if [ -e "${BUILDDIR}" ] ; then
  echo "error: directory ${BUILDDIR} already exists, not proceeding" >&2
  exit 1
fi

########################################################################
# Setup chroot directory
mkdir -p "${R}"

# Check if build directory has enough of free disk space >512MB
if [ "$(df --output=avail ${BUILDDIR} | sed "1d")" -le "524288" ] ; then
  echo "error: ${BUILDDIR} not enough space left to generate the output image!" >&2
  exit 1
fi

########################################################################
copy_custom_files()
{
  local sub_path=$1
  local target_path=$2
  local ext=$3

  if [ -d "${sub_path}" ] ; then
    local num_files=$(count_files "${sub_path}/common/*${ext}")
    if [ ${num_files} -gt 0 ] ; then
      cp -R ${sub_path}/common/*  ${target_path}/
    fi

    num_files=$(count_files "${sub_path}/${SOC_FAMILY}/*${ext}")
    if [ ${num_files} -gt 0 ] ; then
      cp -R ${sub_path}/${SOC_FAMILY}/*  ${target_path}/
    fi

    num_files=$(count_files "${sub_path}/${SOC_FAMILY}/${BOARD}/*${ext}")
    if [ ${num_files} -gt 0 ] ; then
      cp -R ${sub_path}/${SOC_FAMILY}/${BOARD}/*  ${target_path}/
      rm -rf ${target_path}/${BOARD}
    fi
  fi
}

########################################################################
cleanup()
{
  set +x
  set +e

  # Identify and kill all processes still using files
  echo "killing processes using mount point ..."
  fuser -k "${R}"
  sleep 5
  fuser -9 -k -v "${R}"

  # Clean up temporary .password file
  if [ -r ".password" ] ; then
    shred -zu .password
  fi

  # Clean up all temporary mount points
  echo "removing temporary mount points ..."
  umount -l "${R}/proc" 2> /dev/null
  umount -l "${R}/sys" 2> /dev/null
  umount -l "${R}/dev/pts" 2> /dev/null
  umount "$BUILDDIR/mount/boot/firmware" 2> /dev/null
  umount "$BUILDDIR/mount" 2> /dev/null
  losetup -d "$ROOT_LOOP" 2> /dev/null
  losetup -d "$FRMW_LOOP" 2> /dev/null
  trap - 0 1 2 3 6
}

########################################################################
set -e

SCRIPTS_DIR=${BASEDIR}/scripts
BOOTSTRAP_DIR=$(mktemp -u ${SCRIPTS_DIR}/bootstrap.d.XXXXXXXXX)
CUSTOM_DIR=$(mktemp -u ${SCRIPTS_DIR}/custom.d.XXXXXXXXX)
FILES_DIR=$(mktemp -u ${SCRIPTS_DIR}/files.XXXXXXXXX)
DEBS_DIR=$(mktemp -u ${SCRIPTS_DIR}/debs.XXXXXXXXX)

# Prepare scripts for execution
mkdir -p ${SCRIPTS_DIR}

# Cleanup possible left-overs
rm -rf ${SCRIPTS_DIR}/*

mkdir ${FILES_DIR}
mkdir ${BOOTSTRAP_DIR}
mkdir ${CUSTOM_DIR}
mkdir ${DEBS_DIR}

# Prepare files
copy_custom_files "${FILES_D}/generic"   "${FILES_DIR}"
copy_custom_files "${FILES_D}/${CONFIG}" "${FILES_DIR}"

set +e

########################################################################
# read include files
APT_INCLUDES=
APT_EXCLUDES=

apt_include_pkgs=()
for f in "${FILES_DIR}/debootstrap/includes/debian" "${FILES_DIR}/debootstrap/includes/${DEBIAN_RELEASE}"; do
  [ -f "$f" ] && readarray -t tmp_array < "$f" && apt_include_pkgs+=("${tmp_array[@]}")
done
printf -v APT_INCLUDES '%s,' "${apt_include_pkgs[@]}"
APT_INCLUDES=${APT_INCLUDES%,}

apt_exclude_pkgs=()
for f in "${FILES_DIR}/debootstrap/excludes/debian" "${FILES_DIR}/debootstrap/excludes/${DEBIAN_RELEASE}"; do
  [ -f "$f" ] && readarray -t tmp_array < "$f" && apt_exclude_pkgs+=("${tmp_array[@]}")
done
printf -v APT_EXCLUDES '%s,' "${apt_exclude_pkgs[@]}"
APT_EXCLUDES=${APT_EXCLUDES%,}

# Inclduee additional packages, as specified in config file
if [ -n "${APT_CONFIG_INCLUDES}" ] ; then
  APT_INCLUDES="${APT_CONFIG_INCLUDES},${APT_INCLUDES}"
fi
APT_CONFIG_RELEASE_INCLUDES=APT_CONFIG_INCLUDES_${DEBIAN_RELEASE}
if [ -n "${!APT_CONFIG_RELEASE_INCLUDES}" ] ; then
  APT_INCLUDES="${!APT_CONFIG_RELEASE_INCLUDES},${APT_INCLUDES}"
fi

# See if additional packages are to exclude
if [ -n "${APT_CONFIG_EXCLUDES}" ] ; then
  APT_EXCLUDES="${APT_CONFIG_EXCLUDES},${APT_EXCLUDES}"
fi
APT_CONFIG_RELEASE_EXCLUDES=APT_CONFIG_EXCLUDES_${DEBIAN_RELEASE}
if [ -n "${!APT_CONFIG_RELEASE_EXCLUDES}" ] ; then
  APT_EXCLUDES="${!APT_CONFIG_RELEASE_EXCLUDES},${APT_EXCLUDES}"
fi

APT_FORCE_YES="--allow-downgrades --allow-remove-essential"


########################################################################
# Add required packages for the minbase installation
if is_true "${ENABLE_MINBASE}"; then
  APT_INCLUDES="nano,netbase,net-tools,ifupdown,${APT_INCLUDES}"
fi

# Bluetooth requires some dependencies
if is_true "${ENABLE_BTH}"; then
  ENABLE_DEVEL=yes
  ENABLE_DBUS=yes
  ENABLE_SOUND=yes
fi

if is_true "${ENABLE_MESA}"; then
  ENABLE_DEVEL=yes
fi

# Add basic development packages
if is_true "${ENABLE_DEVEL}"; then
  APT_INCLUDES="zlib1g-dev,libzstd-dev,libglib2.0-dev,libudev-dev,libsystemd-dev,libelf-dev,${APT_INCLUDES}"
fi

# Add dbus package, recommended if using systemd
if is_true "${ENABLE_DBUS}"; then
  APT_INCLUDES="dbus,${APT_INCLUDES}"
  if is_true "${ENABLE_DEVEL}"; then
    APT_INCLUDES="libdbus-1-dev,${APT_INCLUDES}"
  fi
fi

if is_true "${ENABLE_X11}"; then
  if is_true "${ENABLE_DEVEL}"; then
    APT_INCLUDES="libx11-dev,libxshmfence-dev,libxext-dev,libxrender-dev,libxfixes-dev,libxi-dev,libxcb1-dev,libx11-xcb-dev,libxkbcommon-dev,libxkbcommon-x11-dev,${APT_INCLUDES}"
  fi
fi

# Add iptables IPv4/IPv6 package
if is_true "${ENABLE_IPTABLES}"; then
  APT_INCLUDES="iptables,iptables-persistent,${APT_INCLUDES}"
fi

if is_true "${ENABLE_SOUND}"; then
  APT_INCLUDES="alsa-utils,libvorbisenc2,${APT_INCLUDES}"

  if is_true "${ENABLE_DEVEL}"; then
    APT_INCLUDES="libjack-jackd2-dev,libasound2-dev,libsndfile1-dev,libogg-dev,libvorbis-dev,libflac-dev,libopus-dev,libfdk-aac-dev,libmp3lame-dev,${APT_INCLUDES}"
    APT_EXCLUDES="libjack-dev,libjack0,${APT_EXCLUDES}"
  fi
fi

# Add openssh server package
if is_true "${ENABLE_SSHD}"; then
  APT_INCLUDES="openssh-server,${APT_INCLUDES}"
fi

if is_true "${ENABLE_BTH}"; then
  APT_INCLUDES="upower,bluez,bluez-tools,libreadline-dev,libdw-dev,libbluetooth-dev,libsbc-dev,libbsd-dev,${APT_INCLUDES}"
fi

if is_true "${ENABLE_MESA}"; then
  APT_INCLUDES="libexpat1-dev,libdrm-dev,${APT_INCLUDES}"
fi


########################################################################
# Call "cleanup" function on various signals and errors
trap cleanup 0 1 2 3 6

set -e

# Prepare bootstrap scripts
copy_custom_files "${BOOTSTRAP_D}/generic"   "${BOOTSTRAP_DIR}" ".sh"
copy_custom_files "${BOOTSTRAP_D}/${CONFIG}" "${BOOTSTRAP_DIR}" ".sh"

num_files=$(count_files "${BOOTSTRAP_DIR}/*.sh")
if [ ${num_files} -gt 0 ] ; then
  # Execute bootstrap scripts
  for SCRIPT in ${BOOTSTRAP_DIR}/*.sh; do
    head -n 3 "${SCRIPT}"
    set +e
    . ${SCRIPT}
    if [ $? -ne 0 ]; then
        echo "error: bootstrap script ${SCRIPT} failed" >&2
        exit ${script_rc}
    fi
  done
fi

mkdir -p "${R}/chroot_scripts"

if [ -d "${CUSTOM_D}" ] ; then
  # Prepare custom scripts
  copy_custom_files "${CUSTOM_D}/generic"	"${CUSTOM_DIR}" ".sh"
  copy_custom_files "${CUSTOM_D}/${CONFIG}"	"${CUSTOM_DIR}" ".sh"

  num_chroot_files=$(count_files "${CUSTOM_DIR}/chroot-*.sh")
  if [ ${num_chroot_files} -gt 0 ] ; then
    for SCRIPT in ${CUSTOM_DIR}/chroot-*.sh; do
	chmod +x ${SCRIPT}
	mv ${SCRIPT} ${R}/chroot_scripts/
    done
  fi

  num_files=$(count_files "${CUSTOM_DIR}/*.sh")
  if [ ${num_files} -gt 0 ] ; then
    # Execute custom scripts
    for SCRIPT in ${CUSTOM_DIR}/*.sh; do
      head -n 3 "${SCRIPT}"
      set +e
      . ${SCRIPT}
      if [ $? -ne 0 ]; then
        echo "error: custom script ${SCRIPT} failed" >&2
        exit ${script_rc}
      fi
    done
  fi

  # Execute custom scripts in chroot
  if [ ${num_chroot_files} -gt 0 ] ; then
    chroot_exec /bin/bash -x <<'EOF'
    for SCRIPT in /chroot_scripts/* ; do
      if [ -f ${SCRIPT} -a -x ${SCRIPT} ] ; then
	set -e
        ${SCRIPT}
	set +e
      fi
    done
EOF
  fi
fi

set -e
rm -rf "${R}/chroot_scripts"


# Generate required machine-id
MACHINE_ID=$(dbus-uuidgen)
echo -n "${MACHINE_ID}" > "${R}/var/lib/dbus/machine-id"
echo -n "${MACHINE_ID}" > "${ETC_DIR}/machine-id"

# APT Cleanup
chroot_exec apt-get -y --purge autoremove
chroot_exec apt-get -y clean

# Unmount mounted filesystems
umount -l "${R}/proc"
umount -l "${R}/sys"

# Clean up directories
rm -rf "${R}/run/*"
rm -rf "${R}/tmp/*"

# Clean up files
rm -f "${ETC_DIR}/ssh/ssh_host_*"
rm -f "${ETC_DIR}/dropbear/dropbear_*"
rm -f "${ETC_DIR}/apt/sources.list.save"
rm -f "${ETC_DIR}/resolvconf/resolv.conf.d/original"
rm -f "${ETC_DIR}/*-"
rm -f "${ETC_DIR}/apt/apt.conf.d/10proxy"
rm -f "${ETC_DIR}/resolv.conf"
rm -f "${R}/root/.bash_history"
rm -f "${R}/var/lib/urandom/random-seed"
rm -f "${R}/initrd.img"
rm -f "${R}/vmlinuz"
rm -f "${R}${QEMU_BINARY}"

echo ""
echo "DONE!"
echo ""
