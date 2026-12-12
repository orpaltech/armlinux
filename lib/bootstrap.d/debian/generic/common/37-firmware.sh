#
# Install firmware files
#

rsync -avz ${FILES_DIR}/firmware/	${LIB_DIR}/firmware

echo "[+] Done."
