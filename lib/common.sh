#!/bin/bash

########################################################################
# common.sh
#
# Description:	This file contains functions used in build scripts.
#
# Author:	Sergey Suloev <ssuloev@orpaltech.ru>
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.
#
# Copyright (C) 2013-2026 ORPAL Technology, Inc.
#
########################################################################

TOTAL_CPU_CORES=$(nproc 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)
SAFE_CPU_JOBS=$(( TOTAL_CPU_CORES / 2 ))
[ "${SAFE_CPU_JOBS}" -lt 1 ] && SAFE_CPU_JOBS=1

# Memory detection block with fallback defaults
RAM_MB=$(awk '/MemAvailable/ {print int($2/1024)}' /proc/meminfo 2>/dev/null)
: "${RAM_MB:=1024}" # Fallback safely to 1GB if parsing fails

SAFE_RAM_JOBS=$(( RAM_MB / 2560 ))
[ "${SAFE_RAM_JOBS}" -lt 1 ] && SAFE_RAM_JOBS=1

if [ "${SAFE_CPU_JOBS}" -lt "${SAFE_RAM_JOBS}" ]; then
    HOST_CPU_CORES=${SAFE_CPU_JOBS}
else
    HOST_CPU_CORES=${SAFE_RAM_JOBS}
fi

echo "Detected: ${TOTAL_CPU_CORES} Physical CPU Cores | ${RAM_MB}MB Available RAM"
echo "Allocating ${HOST_CPU_CORES} thread(s) for compilation."

# ----------------------------------------------------------------------

[ ${SUDO_USER} ] && CURRENT_USER=${SUDO_USER} || CURRENT_USER=$(whoami)


# ----------------------------------------------------------------------
# void display_alert(message, outline, type)
# ----------------------------------------------------------------------

display_alert() {
  # Safely log all parameters using standard formatting
  [[ -n "${LOGDIR}" ]] && echo "Message: $*" >> "${LOGDIR}/debug/output.log"

  local msg="$1"
  local tag="$2"
  local type="$3"
  local tmp=""

  [[ -n "${tag}" ]] && tmp="[\e[0;33m ${tag} \e[0m]"

  case "${type}" in
    err)
      echo -e "[\e[0;31m error \e[0m] ${msg} ${tmp}"
      ;;
    warn)
      echo -e "[\e[0;35m warn  \e[0m] ${msg} ${tmp}"
      ;;
    ext)
      echo -e "[\e[0;32m o.k.  \e[0m] \e[1;32m${msg}\e[0m ${tmp}"
      ;;
    info)
      echo -e "[\e[0;32m o.k.  \e[0m] ${msg} ${tmp}"
      ;;
    *)
      echo -e "[\e[0;32m ....  \e[0m] ${msg} ${tmp}"
      ;;
  esac
}

# ----------------------------------------------------------------------

sudo_init() {
  # Ask for the administrator password upfront
  sudo -v
  [[ $? != 0 ]] && exit 1

  # Keep-alive: update existing `sudo` timestamp until the calling script has finished
  ( while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null ) &
}

# ----------------------------------------------------------------------

pause() {
  local PAUSE_MSG=$1
  local PAUSE_MSG=${PAUSE_MSG:="Press any key to continue or Ctrl+C to exit..."}
  echo "$PAUSE_MSG"
  read -n1 -rs
}

# ----------------------------------------------------------------------

count_files() {
  local file_path="$1"
  # -d prevents ls from stepping inside subdirectories when wildcards expand
  local count=$(ls -d $file_path 2> /dev/null | wc -l)
  echo "$count"
}

# ----------------------------------------------------------------------

is_true() {
    # The ,, syntax forces the string to lowercase instantly
    local val="${1,,}"
    [[ "$val" == "y" || "$val" == "yes" || "$val" == "true" || "$val" == "1" ]]
}

is_false() {
    ! is_true "$1"
}



fn_exists() {
  declare -f -F $1 > /dev/null
  return $?
}

str_replace() {
  local input="$1"
  local src="$2"
  local dst="$3"

  echo -n "${input//$src/$dst}"
}

make_array() {
  #Take all passed arguments and convert commas to spaces
  local input="$*"
  input="${input//,/ }"

  unset temp_array
  temp_array=( $input )
}

ver_compare() {
  # Strip a leading 'v' prefix if it exists to match pure version integers (e.g., v2026.07 -> 2026.07)
  local clean_v1="${1#v}"
  local clean_v2="${2#v}"

  if [[ "${clean_v1}" == "${clean_v2}" ]] ; then
    return 0
  fi

  local ver1=( ${clean_v1//./ } )
  local ver2=( ${clean_v2//./ } )
  local __v_idx

  # fill empty fields in ver1 with zeros
  for ((__v_idx=${#ver1[@]}; __v_idx<${#ver2[@]}; __v_idx++)) ; do
    ver1[__v_idx]=0
  done

  # fill empty fields in ver2 with zeros
  for ((__v_idx=${#ver2[@]}; __v_idx<${#ver1[@]}; __v_idx++)) ; do
    ver2[__v_idx]=0
  done

  for ((__v_idx=0; __v_idx<${#ver1[@]}; __v_idx++)) ; do
    local s1="${ver1[__v_idx]}"
    local s2="${ver2[__v_idx]}"

    # Check if both elements are strictly numeric integers
    if [[ "$s1" =~ ^[0-9]+$ ]] && [[ "$s2" =~ ^[0-9]+$ ]]; then
        # Pure numeric base-10 evaluation path (Safe from alphabetical text)
        if ((10#$s1 > 10#$s2)) ; then
            return 1
        fi
        if ((10#$s1 < 10#$s2)) ; then
            return 2
        fi
    else
        # FALLBACK: Handle non-numeric text components (like "DENX" or "LABEL") using standard string comparison
        if [[ "$s1" > "$s2" ]]; then
            return 1
        fi
        if [[ "$s1" < "$s2" ]]; then
            return 2
        fi
    fi
  done

  return 0
}

is_exported() {
  local var_name="${1}"

  # Fail early if no variable name was passed
  [ -z "${var_name}" ] && return 1

  # Query the declaration properties safely
  declare -p "${var_name}" 2>/dev/null | grep -q 'declare -x'
}

. ${LIBDIR}/update-src-pkg.sh
