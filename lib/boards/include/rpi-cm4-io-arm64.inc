source "${LIBDIR}/boards/include/rpi64.inc"

#
# RaspberryPi CM4 aarch64 configuration
#
BOARD_URL="https://www.raspberrypi.com/products/compute-module-4/"

SOC_NAME="Broadcom BCM2711"
SOC_PLATFORM=bcm2711
RPI_MODEL=4

UBOOT_CONFIG="rpi_4_defconfig"
#UBOOT_USER_CONFIG=

KERNEL_BUILD_FAMILY_CONFIG="linux-rpi-cm4-io-arm64.config"
#KERNEL_BUILD_BOARD_CONFIG=

DTB_FILE="broadcom/bcm2711-rpi-cm4-io.dtb"

QT_DEVICE_CONFIG="linux-rpi4-arm64-vc4-g++"

SUPPORT_ETHERNET=yes
# WiFi/Bluetooth adapter is optional for CM4
SUPPORT_WLAN=no
