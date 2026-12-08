#=============================================================================
# Copyright (c) 2020-2021 Qualcomm Technologies, Inc.
# All Rights Reserved.
# Confidential and Proprietary - Qualcomm Technologies, Inc.
#=============================================================================

# Disable read-ahead swap
echo 0 > /proc/sys/vm/page-cluster

# Disable kernel input_boost (handled by PowerHAL libperfmgr via UCLAMP)
if [ -d /sys/devices/system/cpu/cpu_boost ]; then
	chown system:system /sys/devices/system/cpu/cpu_boost/input_boost_freq
	echo "0:0" > /sys/devices/system/cpu/cpu_boost/input_boost_freq
	echo 0 > /sys/devices/system/cpu/cpu_boost/input_boost_ms
fi

# Enable UFS clock scaling for better idle battery life
echo 1 > /sys/class/scsi_host/host0/../../../clkscale_enable

# Setting b.L scheduler parameters
echo 95 95 > /proc/sys/kernel/sched_upmigrate
echo 85 85 > /proc/sys/kernel/sched_downmigrate
echo 100 > /proc/sys/kernel/sched_group_upmigrate
echo 85 > /proc/sys/kernel/sched_group_downmigrate
echo 1 > /proc/sys/kernel/sched_walt_rotate_big_tasks
echo 400000000 > /proc/sys/kernel/sched_coloc_downmigrate_ns
echo 39000000 39000000 39000000 39000000 39000000 39000000 39000000 5000000 > /proc/sys/kernel/sched_coloc_busy_hyst_cpu_ns
echo 240 > /proc/sys/kernel/sched_coloc_busy_hysteresis_enable_cpus
echo 10 10 10 10 10 10 10 95 > /proc/sys/kernel/sched_coloc_busy_hyst_cpu_busy_pct

# Set threshold for low latency task boost (binder)
echo 325 > /proc/sys/kernel/walt_low_latency_task_threshold
echo 162 > /proc/sys/kernel/sched_min_task_util_for_colocation

# Configure governor settings for silver cluster (LITTLE: cpu0-5)
echo "schedutil" > /sys/devices/system/cpu/cpufreq/policy0/scaling_governor
echo 500 > /sys/devices/system/cpu/cpufreq/policy0/schedutil/rate_limit_us
echo 300000 > /sys/devices/system/cpu/cpufreq/policy0/scaling_min_freq

# Configure governor settings for gold cluster (BIG: cpu6-7)
echo "schedutil" > /sys/devices/system/cpu/cpufreq/policy6/scaling_governor
echo 500 > /sys/devices/system/cpu/cpufreq/policy6/schedutil/rate_limit_us
echo 691200 > /sys/devices/system/cpu/cpufreq/policy6/scaling_min_freq

# Configure bus-dcvs
device=/sys/devices/platform/soc
for cpubw in $device/*cpu-cpu-llcc-bw/devfreq/*cpu-cpu-llcc-bw
do
	[ -d "$cpubw" ] || continue
	cat $cpubw/available_frequencies | cut -d " " -f 1 > $cpubw/min_freq
	echo "4577 7110 9155 12298 14236 15258" > $cpubw/bw_hwmon/mbps_zones
	echo 4 > $cpubw/bw_hwmon/sample_ms
	echo 80 > $cpubw/bw_hwmon/io_percent
	echo 20 > $cpubw/bw_hwmon/hist_memory
	echo 10 > $cpubw/bw_hwmon/hyst_length
	echo 30 > $cpubw/bw_hwmon/down_thres
	echo 0 > $cpubw/bw_hwmon/guard_band_mbps
	echo 250 > $cpubw/bw_hwmon/up_scale
	echo 1600 > $cpubw/bw_hwmon/idle_mbps
	echo 12298 > $cpubw/max_freq
	echo 40 > $cpubw/polling_interval
done

for llccbw in $device/*cpu-llcc-ddr-bw/devfreq/*cpu-llcc-ddr-bw
do
	[ -d "$llccbw" ] || continue
	cat $llccbw/available_frequencies | cut -d " " -f 1 > $llccbw/min_freq
	echo "1720 2086 2929 3879 5931 6515 8136" > $llccbw/bw_hwmon/mbps_zones
	echo 4 > $llccbw/bw_hwmon/sample_ms
	echo 80 > $llccbw/bw_hwmon/io_percent
	echo 20 > $llccbw/bw_hwmon/hist_memory
	echo 10 > $llccbw/bw_hwmon/hyst_length
	echo 30 > $llccbw/bw_hwmon/down_thres
	echo 0 > $llccbw/bw_hwmon/guard_band_mbps
	echo 250 > $llccbw/bw_hwmon/up_scale
	echo 1600 > $llccbw/bw_hwmon/idle_mbps
	echo 6515 > $llccbw/max_freq
	echo 40 > $llccbw/polling_interval
done

for l3bw in $device/*snoop-l3-bw/devfreq/*snoop-l3-bw
do
	[ -d "$l3bw" ] || continue
	cat $l3bw/available_frequencies | cut -d " " -f 1 > $l3bw/min_freq
	echo 4 > $l3bw/bw_hwmon/sample_ms
	echo 10 > $l3bw/bw_hwmon/io_percent
	echo 20 > $l3bw/bw_hwmon/hist_memory
	echo 10 > $l3bw/bw_hwmon/hyst_length
	echo 0 > $l3bw/bw_hwmon/down_thres
	echo 0 > $l3bw/bw_hwmon/guard_band_mbps
	echo 0 > $l3bw/bw_hwmon/up_scale
	echo 1600 > $l3bw/bw_hwmon/idle_mbps
	echo 9155 > $l3bw/max_freq
	echo 40 > $l3bw/polling_interval
done

# Configure mem_latency settings for LLCC and DDR scaling and qoslat
for memlat in $device/*lat/devfreq/*lat
do
	[ -d "$memlat" ] || continue
	cat $memlat/available_frequencies | cut -d " " -f 1 > $memlat/min_freq
	echo 8 > $memlat/polling_interval
	echo 400 > $memlat/mem_latency/ratio_ceil
done

# Configure compute settings for gold latfloor
for latfloor in $device/*cpu4-cpu*latfloor/devfreq/*cpu4-cpu*latfloor
do
	[ -d "$latfloor" ] || continue
	cat $latfloor/available_frequencies | cut -d " " -f 1 > $latfloor/min_freq
	echo 8 > $latfloor/polling_interval
done

# Configure mem_latency settings for prime latfloor
for latfloor in $device/*cpu7-cpu*latfloor/devfreq/*cpu7-cpu*latfloor
do
	[ -d "$latfloor" ] || continue
	cat $latfloor/available_frequencies | cut -d " " -f 1 > $latfloor/min_freq
	echo 8 > $latfloor/polling_interval
	echo 25000 > $latfloor/mem_latency/ratio_ceil
done

# CPU4/5/6 L3 ratio ceil
for cpu in 4 5 6
do
	for l3gold in $device/*cpu${cpu}-cpu-l3-lat/devfreq/*cpu${cpu}-cpu-l3-lat
	do
		[ -d "$l3gold" ] && echo 4000 > $l3gold/mem_latency/ratio_ceil
	done
done

# Prime L3 ratio ceil
for l3prime in $device/*cpu7-cpu-l3-lat/devfreq/*cpu7-cpu-l3-lat
do
	[ -d "$l3prime" ] && echo 20000 > $l3prime/mem_latency/ratio_ceil
done

# qoslat ratio ceil
for qoslat in $device/*qoslat/devfreq/*qoslat
do
	[ -d "$qoslat" ] && echo 50 > $qoslat/mem_latency/ratio_ceil
done

if [ -f /sys/module/lpm_levels/parameters/sleep_disabled ]; then
	echo N > /sys/module/lpm_levels/parameters/sleep_disabled
fi

# Remove unused swapfile
rm -rf /data/vendor/swap
sync

# Let kernel know our image version/variant/crm_version
if [ -f /sys/devices/soc0/select_image ]; then
	image_version="10:"
	image_version+=`getprop ro.build.id`
	image_version+=":"
	image_version+=`getprop ro.build.version.incremental`
	image_variant=`getprop ro.product.name`
	image_variant+="-"
	image_variant+=`getprop ro.build.type`
	oem_version=`getprop ro.build.version.codename`
	echo 10 > /sys/devices/soc0/select_image
	echo $image_version > /sys/devices/soc0/image_version
	echo $image_variant > /sys/devices/soc0/image_variant
	echo $oem_version > /sys/devices/soc0/image_crm_version
fi

setprop vendor.post_boot.parsed 1
