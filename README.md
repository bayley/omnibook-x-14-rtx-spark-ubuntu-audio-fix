# Audio fix for the HP OmniBook X 14 (RTX Spark) on Ubuntu

Gets the internal speakers, headphone jack and microphones detected on the
**HP OmniBook X Laptop 14-ks0xxx, board `8F22`**, where Ubuntu 26.04 shows only
"Dummy Output".

> **Unofficial and experimental.** Developed on one laptop with help from Claude
> (Anthropic). Not affiliated with HP, NVIDIA, Canonical, Cirrus Logic or
> MediaTek. Use it at your own risk.

## Status (2026-12-19)

| Part | Status |
|---|---|
| Sound card, speakers, headphones and mic appear | Works on the test laptop. Speakers confirmed by ear. Headphones and mics are detected but not yet reported as tested |
| Amp sometimes lost at boot (timing bug) | Fix installed. Five good boots in a row so far, so more testing is needed |
| Sound sometimes 25 s late after boot (second timing bug) | Fix installed. One boot so far, ready at 10.4 s. More testing is needed |
| Real speaker tuning from HP's driver | Works on the test laptop. Both amps load the tuning and apply the factory calibration |

Without the tuning, the amps run in a protective mode: quiet, and a mono mix.

## Is this for my laptop?

```
cat /sys/class/dmi/id/board_name     # must print 8F22
uname -r                             # tested with 7.0.0-2027-nvidia-bos
sudo dmesg | grep "no card from this controller"
```

The install scripts refuse to run on any other board. **Do not bypass that check
for the tuning files.** They set electrical and speaker protection limits, and the
wrong ones can damage speakers.

Secure Boot must be off, or you must sign the modules yourself.

## Install

You need the RTX Spark PPA packages (kernel and `alsa-ucm-conf`), kernel headers,
`gcc` and `make`.

```
./build.sh
sudo ./install.sh
```

Reboot. The speakers should now appear in Settings > Sound. With the tuning installed,
"Dummy Output" may show for the first 10-15 seconds after boot while the amps load it.

### Optional: speaker tuning

HP's tuning files are not in this repo because they belong to HP and Cirrus Logic.
Download SoftPaq **sp175087** ("Cirrus Logic SoundWire Audio Driver") from HP's
support page for this laptop, then run:

```
sudo apt install 7zip
./extract-tuning.sh /path/to/sp175087.exe    # unpacks it, never runs it
sudo ./install-tuning.sh
```

1. Turn the volume **right down**. The speakers may become much louder.
2. Shut down fully, then start up again.
3. Raise the volume gradually. Stop if you hear buzzing or crackling.

To check that it loaded:

```
sudo dmesg | grep cs35l56
```

You want lines naming the `.wmfw` and `.bin` files, then `Calibration applied`.
`FIRMWARE_MISSING` means the tuning did not load.

## Uninstall

```
sudo ./uninstall-tuning.sh
sudo ./uninstall.sh
```

Then shut down fully and start up again. The scripts only add files, so this
restores the stock setup.

## After a kernel update

The drivers are built for one exact kernel version, so an update can bring back
"Dummy Output". Check first whether the new kernel works without this fix. If not,
apply `patches/` to that kernel's source. `build.sh` stops on other versions
unless you set `FORCE=1`.

## How it works

See [NOTES.md](NOTES.md) for the diagnosis, the evidence and the open questions.

## Contributing

Reports are welcome, especially from other boots and other 8F22 laptops. Please
include your kernel version, BIOS version and
`sudo dmesg | grep -iE 'cs35l56|cs42l43|soundwire|mtk_sdw'`. Please do not post HP's
firmware files.

## Licence

Kernel code, patches and scripts: GPL-2.0 ([LICENSE](LICENSE)). ALSA profiles in
`files/*.conf`: BSD-3-Clause ([LICENSE.BSD-3-Clause](LICENSE.BSD-3-Clause)).
`src/` is derived from Ubuntu's `linux-nvidia-bos` 7.0.0-2027.28 source and keeps its
original copyright notices. Changes are in `patches/`, plus an include path in one Makefile so it
builds outside the kernel tree.
