# Limeboard releases

Validated software sets for the Citronics Limeboard (Fairphone 2 CiSoM), and
the procedure to install them. Installing a set upgrades or restores a board
to the current software, whatever it ran before, including when it no longer
boots.

## Sets

| Set | Ubuntu | Kernel | U-Boot | Image | MCU firmware |
|---|---|---|---|---|---|
| [lime-fp2-26.04.1-6.12.120](https://github.com/Citronics/limeboard-releases/releases/tag/lime-fp2-26.04.1-6.12.120) | 26.04.1 LTS | 6.12.120 (package 3.2.16) | [citronics-2027.01-rc2-00139](https://github.com/Citronics/u-boot/releases/tag/citronics-2027.01-rc2-00139-gfe07c7e77bd8) | [debos-citronics](https://github.com/Citronics/debos-citronics) `6b324bc` | Limeboard I/O 1.3 |

A set is named after the carrier and board, the Ubuntu release and the kernel.
A set that changes something else with the same Ubuntu release and kernel gets
a suffix: `-r2`, `-r3`. A published set is never modified.

| Release file | Content |
|---|---|
| `u-boot-fp2.img` | U-Boot, for the `boot` partition |
| `sparse-ubuntu-lime-fp2.img` | the system image, sparse, for the `userdata` partition |
| `ubuntu-lime-fp2.img.xz` | the same image, raw and compressed, for a microSD card or a USB disk |
| `ubuntu-lime-fp2.img.licenses.txt` | licences of the software in the image |
| `MANIFEST` | origin of each file, versions of the main packages |
| `SHA256SUMS` | checksums |

## Installing a release set

> [!WARNING]
> Installing a set erases all data on the board. Back up what you want to keep first.

Needs a Linux computer and the board's USB-C cable. Commands run on the
computer unless marked "on the board".

### 1. Install fastboot

```sh
sudo apt install fastboot
```

### 2. Download the set

```sh
SET=lime-fp2-26.04.1-6.12.120
mkdir "$SET" && cd "$SET"
for f in u-boot-fp2.img sparse-ubuntu-lime-fp2.img SHA256SUMS; do
  wget "https://github.com/Citronics/limeboard-releases/releases/download/$SET/$f"
done
sha256sum -c --ignore-missing SHA256SUMS
```

### 3. Enter fastboot mode

Set the board to Debug mode
([board configurations](https://wiki.citronics.eu/Board_configurations)) and
connect it to the computer with the USB-C cable. Then either:

- **The board runs Linux and you can log in.** On the board:

  ```sh
  sudo sh -c 'sync; busybox devmem 0xfe80565c 32 0x77665500; echo b > /proc/sysrq-trigger'
  ```

  This writes the reboot-to-fastboot code read by the primary bootloader
  (`aboot`) and resets the board. `sudo reboot bootloader` does not work with
  the current kernel: the board restarts normally.

- **Otherwise.** Power the board with the `DWN` and `TRIG` pins of the
  `FP2 Buttons` header shorted
  ([location](https://wiki.citronics.eu/Board_configurations#Fastboot_/_recovery_access)).
  Remove the short once in fastboot mode, or the board comes back to fastboot
  mode after step 5.

```sh
fastboot devices
```

### 4. Flash U-Boot

`aboot` starts U-Boot from the `boot` partition; U-Boot starts the system from
the image.

```sh
fastboot flash boot u-boot-fp2.img
```

### 5. Flash the system image

```sh
fastboot flash userdata sparse-ubuntu-lime-fp2.img
fastboot reboot
```

About 2 minutes. The warning `skip copying userdata image avb footer` is
expected.

### 6. Log in over USB

In Debug mode the board is a USB network adapter and gives the computer an
address in `10.250.0.0/16` by DHCP. The board's address is the computer's
address minus one (computer `10.250.180.146`, board `10.250.180.145`). User
`citro`, password `citro`; change the password.

```sh
ssh citro@10.250.180.145
```

### 7. Connect the board to a network

On the board, Wi-Fi:

```sh
sudo nmcli dev wifi connect "<network name>" password "<password>"
```

or, in Default mode, Ethernet on the carrier.

### 8. Update the system

On the board:

```sh
sudo apt update && sudo apt upgrade
```

If `apt` reports that its lock is held, the automatic update is running:
retry a few minutes later.

### 9. Install the MCU firmware

The STM32 is reachable in Default mode only. On the board, `sudo poweroff`,
set the board to Default mode, power it
([power modes](https://wiki.citronics.eu/Power_modes)), log in over the
network of step 7, then on the board:

```sh
sudo limeboard-config firmware install
```

It flashes the Limeboard I/O firmware shipped in the image, or prints
`already up to date` if the STM32 already runs that version. A replaced
firmware is saved in `/var/backups/limeboard`. If it prints
`no Limeboard found on USB`, retry after a few seconds.

### 10. Check the board

On the board:

| Command | Expected |
|---|---|
| `uname -r` | contains `citronics-lime-fp2` |
| `grep -o 'citronics.carrier=[a-z]*' /proc/cmdline` | `citronics.carrier=limeboard` (Default mode) |
| `limeboard-config firmware` | same version after `running:` and `shipped:` |

## Other images

Other systems and newer builds: see
[debos-citronics](https://github.com/Citronics/debos-citronics#flashing).
Steps 3 and 4 above apply to them too.

## License

Documentation and tools of this repository: MIT. Software in the images: see
`ubuntu-lime-fp2.img.licenses.txt` in each release.
