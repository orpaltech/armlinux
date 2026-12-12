#!/bin/bash

########################################################################
# update_src_pkg.sh
#
# Description:  The function for updating source packages.
#
# Author:       Sergey Suloev <ssuloev@orpaltech.ru>
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.
#
# Copyright (C) 2013-2026 ORPAL Technology, Inc.
#
########################################################################

update_src_pkg() {
    local pkg_name="$1"
    local pkg_ver="$2"
    local pkg_src_dir="$3"
    local pkg_repo_url="$4"
    local pkg_branch="$5"
    local pkg_tag="$6"
    local branch_or_tag=""
    local old_url=""
    local pkg_fetch_depth=""

    local git_cmd="${GIT}"

    if [ -z "${pkg_name}" ] || [ -z "${pkg_src_dir}" ] || [ -z "${pkg_repo_url}" ]; then
        echo "[-] Error: Missing mandatory fields for update_src_pkg" >&2
        return 1
    fi

    if [ -n "${GIT_MIRROR_ROOT}" ]; then
        local mirror_repo_url="${GIT_MIRROR_ROOT}/${pkg_name}.git"
        if git_repo_exists "${mirror_repo_url}"; then
            pkg_repo_url=${mirror_repo_url}
        fi
    fi

    [[ -n "${pkg_tag}" ]] && branch_or_tag="tags/${pkg_tag}" || branch_or_tag="${pkg_branch}"

    display_alert "Prepare sources..." "${pkg_name} ${pkg_ver} | ${pkg_repo_url} | ${branch_or_tag}" "info"

    if is_true "${PKG_FORCE_UPDATE}"; then
        echo "Force ${pkg_name} source update"
        rm -rf "${pkg_src_dir}"
    fi

    if [ -d "${pkg_src_dir}/.git" ]; then
        old_url=$(${REALGIT:-git} -C "${pkg_src_dir}" config --get remote.origin.url 2>/dev/null)
        if [ "${old_url}" != "${pkg_repo_url}" ]; then
            rm -rf "${pkg_src_dir}"
        fi
    fi

    if is_false "${PKG_ASSUME_OFFLINE}"; then
	if [ -n "${PKG_FETCH_DEPTH}" ]; then
	    pkg_fetch_depth="--depth=${PKG_FETCH_DEPTH}"
	fi

	if [ -d "${pkg_src_dir}/.git" ]; then
	    # ---------------- EXISTING REPO PATH ----------------
	    if [ -n "${pkg_tag}" ]; then
		echo "Fetching specific tag only: tags/${pkg_tag}"

		# OPTIMIZED: Fetch ONLY the single target tag reference, avoiding all other historical baggage
		$git_cmd -C "${pkg_src_dir}" fetch origin ${pkg_fetch_depth} "refs/tags/${pkg_tag}:refs/tags/${pkg_tag}"

		if [ $? -ne 0 ]; then
		    echo "[-] Error: Failed to fetch tag reference 'refs/tags/${pkg_tag}' from remote." >&2
		    return 1
		fi
	    else
		# Clean branch fetch
		$git_cmd -C "${pkg_src_dir}" fetch origin ${pkg_fetch_depth} || return 1
	    fi

            $git_cmd -C "${pkg_src_dir}" reset --hard || return 1

            if is_true "${PKG_FORCE_CLEAN}"; then
                $git_cmd -C "${pkg_src_dir}" clean -fdx || return 1
            fi

            if [ -n "${pkg_tag}" ]; then
                echo "Checking out tag: tags/${pkg_tag}"
                $git_cmd -C "${pkg_src_dir}" checkout "tags/${pkg_tag}" || return 1
            else
                echo "Checking out branch: ${pkg_branch}"
                $git_cmd -C "${pkg_src_dir}" checkout -B "${pkg_branch}" "origin/${pkg_branch}" || return 1
                $git_cmd -C "${pkg_src_dir}" pull || return 1
            fi
        else
            # ---------------- NEW CLEAN CLONE PATH ----------------
            [ -d "${pkg_src_dir}" ] && rm -rf "${pkg_src_dir}"

            if [ -n "${pkg_tag}" ]; then
                echo "Cloning specific tag directly: ${pkg_tag}"

                # By cloning the tag directly with depth=1, you download MBs instead of GBs
                $git_cmd clone ${pkg_fetch_depth} --branch "${pkg_tag}" "${pkg_repo_url}" "${pkg_src_dir}" || return 1
            else
                echo "Cloning branch: ${pkg_branch}"
                $git_cmd clone ${pkg_fetch_depth} -b "${pkg_branch}" "${pkg_repo_url}" "${pkg_src_dir}" || return 1
            fi

            $git_cmd -C "${pkg_src_dir}" config --local safe.directory "${pkg_src_dir}" 2>/dev/null || true
        fi

        echo "Updating submodules..."
        $git_cmd -C "${pkg_src_dir}" submodule update --init --recursive || return 1
    fi

    display_alert "Sources ready" "${pkg_name} ${pkg_ver}" "info"

    return 0
}
