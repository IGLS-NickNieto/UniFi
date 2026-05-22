# Debian 13 Hyper-V unattended install for UniFi

d-i debian-installer/locale string en_US.UTF-8
d-i keyboard-configuration/xkb-keymap select us
d-i console-setup/ask_detect boolean false
d-i netcfg/choose_interface select auto
d-i netcfg/get_hostname string __HOSTNAME__
d-i netcfg/get_domain string localdomain
d-i netcfg/wireless_wep string
d-i hw-detect/load_firmware boolean true

d-i mirror/country string manual
d-i mirror/http/hostname string deb.debian.org
d-i mirror/http/directory string /debian
d-i mirror/http/proxy string
d-i apt-setup/services-select multiselect security, updates

d-i passwd/root-login boolean false
d-i passwd/root-password-crypted password !
d-i passwd/make-user boolean false

d-i clock-setup/utc boolean true
d-i time/zone string __TIMEZONE__
d-i clock-setup/ntp boolean true

d-i partman-auto/disk string /dev/sda
d-i partman-auto/method string regular
d-i partman-partitioning/confirm_write_new_label boolean true
d-i partman-auto/choose_recipe select atomic
d-i partman/choose_partition select finish
d-i partman/confirm boolean true
d-i partman/confirm_nooverwrite boolean true

tasksel tasksel/first multiselect standard, ssh-server
d-i pkgsel/include string ca-certificates curl git gnupg sudo ufw wget
d-i pkgsel/upgrade select none
popularity-contest popularity-contest/participate boolean false

d-i grub-installer/only_debian boolean true
d-i grub-installer/with_other_os boolean true
d-i finish-install/reboot_in_progress note

d-i preseed/late_command string \
    in-target /usr/sbin/adduser --disabled-password --gecos "UniFi Admin" __GUEST_USER__; \
    in-target /usr/sbin/adduser __GUEST_USER__ sudo; \
    in-target /usr/bin/install -d -m 700 -o __GUEST_USER__ -g __GUEST_USER__ /home/__GUEST_USER__/.ssh; \
    wget -O /target/home/__GUEST_USER__/.ssh/authorized_keys __PROVISION_BASE_URL__/authorized_keys; \
    in-target /bin/chown __GUEST_USER__:__GUEST_USER__ /home/__GUEST_USER__/.ssh/authorized_keys; \
    in-target /bin/chmod 600 /home/__GUEST_USER__/.ssh/authorized_keys; \
    mkdir -p /target/usr/local/sbin /target/etc/systemd/system; \
    wget -O /target/usr/local/sbin/unifi-firstboot.sh __PROVISION_BASE_URL__/unifi-firstboot.sh; \
    wget -O /target/etc/systemd/system/unifi-firstboot.service __PROVISION_BASE_URL__/unifi-firstboot.service; \
    chmod 0755 /target/usr/local/sbin/unifi-firstboot.sh; \
    in-target /bin/systemctl enable unifi-firstboot.service
