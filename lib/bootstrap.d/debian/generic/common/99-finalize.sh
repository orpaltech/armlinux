#
# Reduce system disk usage
#

# Reduce the image size by various operations
if is_true "${ENABLE_REDUCE}" ; then
  if is_true "${REDUCE_APT}" ; then
    # Install dpkg configuration file
    if is_true "${REDUCE_DOC}" || is_true "${REDUCE_MAN}" ; then
      install_readonly "${FILES_DIR}/dpkg/01nodoc" "${ETC_DIR}/dpkg/dpkg.cfg.d/01nodoc"
    fi

    # Install APT configuration files
    install_readonly "${FILES_DIR}/apt/02nocache" "${ETC_DIR}/apt/apt.conf.d/02nocache"
    install_readonly "${FILES_DIR}/apt/03compress" "${ETC_DIR}/apt/apt.conf.d/03compress"
    install_readonly "${FILES_DIR}/apt/04norecommends" "${ETC_DIR}/apt/apt.conf.d/04norecommends"

    # Remove APT cache files safely
    rm -f "${R}/var/cache/apt/pkgcache.bin" "${R}/var/cache/apt/srcpkgcache.bin"
  fi

  # Remove all doc files (Space-safe zero-delimiter pattern)
  if is_true "${REDUCE_DOC}" ; then
    find "${R}/usr/share/doc" -depth -type f ! -name copyright -print0 | xargs -0 rm -f 2>/dev/null || true
    find "${R}/usr/share/doc" -empty -delete 2>/dev/null || true
  fi

  # Remove all man pages and info files
  if is_true "${REDUCE_MAN}" ; then
    rm -rf "${R}/usr/share/man" "${R}/usr/share/groff" "${R}/usr/share/info" "${R}/usr/share/lintian" "${R}/usr/share/linda" "${R}/var/cache/man"
  fi

  # Remove all locale translation files (Bulletproof executive deletion)
  if is_true "${REDUCE_LOCALE}" ; then
    find "${R}/usr/share/locale" -mindepth 1 -maxdepth 1 ! -name 'en' -exec rm -rf {} +
  fi

  # Remove hwdb PCI device classes (FIXED: Targeted to target rootfs directory path)
  if is_true "${REDUCE_HWDB}" ; then
    rm -rf "${R}/lib/udev/hwdb.d"/20-pci-*
  fi

  # Replace bash shell by dash shell (experimental)
  if is_true "${REDUCE_BASH}" ; then
    echo "Yes, do as I say!" | chroot_exec apt-get purge -qq -y ${APT_FORCE_YES} bash
    chroot_exec update-alternatives --install /bin/bash bash /bin/dash 100
  fi

  # Clean APT lists completely and LEAVE them clean to prevent target re-bloat
  rm -rf "${R}/var/lib/apt/lists"/*
fi

# Restore original resolv.conf file
chroot_exec rm -f /etc/resolv.conf
chroot_exec mv /etc/resolv.conf.orig /etc/resolv.conf

echo "[+] Done."
