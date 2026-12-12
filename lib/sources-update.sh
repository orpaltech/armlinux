#!/bin/bash

########################################################################
# sources-update.sh
#
# Description:	U-Boot, Firmware and Kernel preparation script
#		for ORPALTECH ARMLINUX build framework.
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


cleanup_patches() {
    local src_dir="${1}"

    # Fallback to current working directory if no path parameter was provided
    if [ -z "${src_dir}" ]; then
        src_dir="."
    fi

    # Fail gracefully if the specified folder path doesn't physically exist
    if [ ! -d "${src_dir}" ]; then
        echo "error: specified source directory '${src_dir}' not found!" >&2
        return 1
    fi

    echo "Reverting previous patches in '${src_dir}' ..."

    local git_cmd=${REALGIT}

    # Identify all tracked files that contain code modifications INSIDE the target path context [1]
    local modified_files=$(${git_cmd} -C "${src_dir}" diff --name-only)

    if [ -n "${modified_files}" ]; then
        # Revert only the modified files using the same target directory context boundary [1]
        echo "${modified_files}" | xargs ${git_cmd} -C "${src_dir}" checkout --
    fi

    # Safely delete ONLY untracked files sitting inside the source repository
    # using -d (directories) and -f (force).
    # This wipes out leftover patch creations but leaves output binaries completely pristine
    ${git_cmd} -C "${src_dir}" clean -fd
    echo "[+] Done. Tracked and untracked source mutations in '${src_dir}' cleared."

    return 0
}

get_highest_point_release() {
    local repo_url="${1}"
    local baseline_tag="${2}"
    local git_cmd=${GIT}

    # If baseline tag string is empty, exit early
    if [ -z "${baseline_tag}" ]; then
        echo "${baseline_tag}"
        return 0
    fi

    # Cleanly strip a leading 'v' prefix if it exists to safely extract numbers
    local raw_tag="${baseline_tag#v}"

    # Extract the exact Major.Minor boundary signature (e.g., "7.0" from "7.0.10")
    local branch_series=$(echo "${raw_tag}" | cut -d'.' -f1,2)

    # Query the remote server tag text references instantly over the wire
    # This filters out release candidates (-rc) and strictly locks onto your branch series prefix
    local remote_tags=$(${git_cmd} ls-remote --tags "${repo_url}" 2>/dev/null | awk -F'refs/tags/' '{print $2}' | grep -v '\^{}' | tr -d '\r' | grep -v '\-rc' | grep "^v\?${branch_series}\." | sort -V)

    # Loop and run ver_compare to isolate the absolute highest available point release
    local highest_tag="${baseline_tag}"
    local tag_to_check
    for tag_to_check in ${remote_tags}; do
        ver_compare "${tag_to_check}" "${highest_tag}"
        if [ $? -eq 1 ]; then
            highest_tag="${tag_to_check}"
        fi
    done

    # Output only the final resolved tag string back to the calling assignment block
    echo "${highest_tag}"
    return 0
}

update_bootloader() {
    local uboot_source_dir="${UBOOT_BASE_DIR}"
    local rc=0

    if [ "${BOOTLOADER}" = "uboot" ] ; then
        mkdir -p "${UBOOT_BASE_DIR}"

	local force_update=n
        local force_clean=n
        if [[ $CLEAN =~ (^|,)"uboot"(,|$) ]] ; then
	    force_clean=y
        fi

	local target_tag="${UBOOT_REPO_TAG}"

	PKG_FORCE_UPDATE=${force_update} \
	PKG_FORCE_CLEAN=${force_clean} \
	PKG_FETCH_DEPTH=1 \
        update_src_pkg \
            "uboot_${UBOOT_REPO_NAME}" \
            "${target_tag:-$UBOOT_REPO_BRANCH}" \
            "${uboot_source_dir}" \
            "${UBOOT_REPO_URL}" \
            "${UBOOT_REPO_BRANCH}" \
            "${target_tag}"

        rc=$?
        [ ${rc} -eq 0 ] || return ${rc}

	if is_false "${force_update}" && is_false "${force_clean}"; then
	    cleanup_patches "${uboot_source_dir}"
	fi

        # Handle post-checkout cleanup rules safely
        rm -f "${uboot_source_dir}"/*.bin
        echo "[+] U-Boot update: Done."
    fi

    UBOOT_SOURCE_DIR="${uboot_source_dir}"

    return 0
}

#-----------------------------------------------------------------------

update_kernel() {
    local kernel_base_dir="${KERNEL_ROOT_DIR}/${KERNEL_REPO_NAME}"
    local kernel_source_dir=""
    local rc=0

    mkdir -p "${kernel_base_dir}"

    # Pathway A: Handle raw alternative compression tarball deployments
    if is_true "${KERNEL_USE_ALT}"; then
        kernel_source_dir="${kernel_base_dir}/alt"
        display_alert "Extracting kernel from" "${KERNEL_REPO_NAME} | ${KERNEL_ALT_URL}" "info"

	mkdir -p "${kernel_source_dir}"
	sudo rm -rf "${kernel_source_dir:?}"/*

	local tar_name=$(basename "${KERNEL_ALT_URL}")
	local tar_path="${kernel_base_dir}/${tar_name}"

	if [ ! -f "${tar_path}" ] ; then
	    wget -O "${tar_path}" "${KERNEL_ALT_URL}" || return 1
	fi

	tar -xvf "${tar_path}" --strip-components=1 -C "${kernel_source_dir}" || return 1

    # Pathway B: Handle standard Git source workflows
    else
	kernel_source_dir="${kernel_base_dir}/git"

	local force_update=n
	local force_clean=n
	if [[ ${CLEAN} =~ (^|,)"kernel"(,|$) ]] ; then
	    force_clean=y
	fi

        # Handle dynamic shallow mapping parameters safely
        local fetch_depth=""
        local target_tag="${KERNEL_REPO_TAG}"
        local target_branch="${KERNEL_REPO_BRANCH}"

	# Dynamically check for a newer stable kernel point release
	if [ -n "${target_tag}" ] && is_true "${KERNEL_WARN_NEWER_TAG}"; then
		echo "Checking for newer Kernel point releases..."
		local highest_tag=$(get_highest_point_release "${KERNEL_REPO_URL}" "${target_tag}")
		if [ "${highest_tag}" != "${target_tag}" ]; then
		    display_alert "Upgrade" "Next Kernel version: ${highest_tag} > ${target_tag}" "warn"

		    local timeout=15
		    # Let the developer decide whether to stop or continue
		    echo -n -e "\e[1;33m>>> Newer point release discovered. Continue building with baseline ${target_tag}? [Y/n] (Auto-continuing in ${timeout}s...): \e[0m"

		    local user_choice
		    # Read a single character with a safe 10-second automation timeout threshold
		    read -t $timeout -n 1 -r user_choice
		    echo "" # Print a clean newline after the keystroke input

		    # The ,, syntax converts the character response to lowercase instantly
		    if [[ "${user_choice,,}" == "n" ]]; then
		        display_alert "Abort" "Build halted manually by user to update configuration." "err"
		        return 1
		    fi
		fi
	fi

	if [ -n "${KERNEL_REPO_COMMIT}" ] ; then
                # HASH: We must track full history to find the isolated commit hash
		target_tag="";
		fetch_depth=""
	else
                # TAG OR BRANCH: Enforce shallow clone (depth 1) for rapid speeds
		fetch_depth="1"
	fi

	[[ -d "${kernel_source_dir}" ]] && sudo chown -R "${CURRENT_USER}:$(id -gn "${CURRENT_USER}")" "${kernel_source_dir}/"

	PKG_FORCE_UPDATE=${force_update} \
	PKG_FORCE_CLEAN=${force_clean} \
	PKG_FETCH_DEPTH=${fetch_depth} \
	    update_src_pkg \
                "kernel_${KERNEL_REPO_NAME}" \
                "${KERNEL_REPO_COMMIT:-${target_tag:-$KERNEL_REPO_BRANCH}}" \
                "${kernel_source_dir}" \
                "${KERNEL_REPO_URL}" \
                "${target_branch}" \
                "${target_tag}"

        rc=$?
        [ ${rc} -eq 0 ] || return ${rc}

        # Handle post-checkout commit pinning if a raw hash was requested
        if [ -n "${KERNEL_REPO_COMMIT}" ] ; then
                echo "[+] Pinning kernel to explicit commit: ${KERNEL_REPO_COMMIT}"
                ${GIT} -C "${kernel_source_dir}" checkout "${KERNEL_REPO_COMMIT}" || return 1
        fi

	# Run patch cleanup AFTER the repository is completely locked onto
        # its final target commit state
	if is_false "${force_update}" && is_false "${force_clean}"; then
	    cleanup_patches "${kernel_source_dir}"
	fi
    fi

    KERNEL_SOURCE_DIR="${kernel_source_dir}"

    echo "[+] Kernel update: Done."
    return 0
}
