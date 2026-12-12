#
# Update mdev configuration
#
SOURCE_NAME=$(basename ${BASH_SOURCE[0]})

#
# ############ helper functions ##############
#
mdev_conf()
{
	LINE="rtc1 0:0 660 @hwclock -s -l -f /dev/rtc1"
	FILE="${ETC_DIR}/mdev.conf"

	grep -qF "$LINE" "$FILE" || echo "$LINE" >> "$FILE"
}


#
# ############ install packages ##############
#

mdev_conf
