/^    start macloader$/c\
    exec_start macloader\n    write /sys/kernel/boot_wlan/boot_wlan 1
/^service macloader \/vendor\/bin\/hw\/macloader$/a\
    timeout_period 15
