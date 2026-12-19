# Technical notes

Test system: board 8F22, BIOS F.07, Ubuntu 26.04.1, kernel `7.0.0-2027-nvidia-bos`
(7.0.0-2027.28), `alsa-ucm-conf` 1.2.15.3-1ubuntu1.8~rtxspark2.

## Hardware

| Device | Address | Role |
|---|---|---|
| CS35L56 rev B0 | `sdw:0:0:01fa:3556:01:0` | Right speaker amp (link 0, uid 0) |
| CS35L56 rev B0 | `sdw:0:0:01fa:3556:01:1` | Left speaker amp (link 0, uid 1) |
| CS42L43 | `sdw:0:1:01fa:4243:01` | Headphone jack and microphones (link 1) |

Left and right come from the file names in HP's Windows driver (`rw_l0u0`,
`lw_l0u1`). Both links belong to the MediaTek MT8901 SoundWire controller
(`NVDA9100`, driver `soundwire-mtk`).

## Problem 1: no sound card

The log says `no card from this controller`. `soundwire-mtk` creates a card only if
the devices match its table in `mtk-sdw-mach.c`. The Cirrus entries cover 4 amps on
link 0 with the codec on link 1, and 2 or 4 amps sharing link 1 with the codec. This
laptop has **2 amps on link 0 and the codec on link 1**, which is not listed.

- `patches/0001` adds that layout. It must follow the 4-amp entry.
- The stock UCM profile would pick its 4-amp variant, because it only checks for an
  amp on link 0. `files/` adds a 2-amp profile, selected by the card's long name
  (`HP-HPOmniBookXLaptop14_ks0xxx-8F22`), so no packaged file changes.

Result: the card registers and all outputs and inputs appear in PipeWire.

## Problem 2: an amp sometimes disappears at boot

Symptom: "Dummy Output" although every module is loaded, one amp `UNATTACHED` in
`/sys/bus/soundwire/devices/*/status`, a burst of `slave not attached` messages, and
`snd_soc_register_card failed -517`.

About 2 s after link init, `mtk_sdw_attach_check_work()` checks whether anything
attached. It disables interrupt handling and cancels the status work before looking,
even on a healthy link. If an amp is re-enumerating after its soft reset, its pending
re-poll is dropped and it stays detached.

| Boot | Driver | Check due | Amps starting up | Result |
|---|---|---|---|---|
| 1 | stock | ~6.87 s | 7.56-7.58 s | no overlap (no card, problem 1) |
| 2 | 0001 | ~5.04 s | 7.66-7.68 s | works |
| 3 | 0001 | ~5.03 s | 5.00-5.05 s | **amp lost** |
| 4 | 0001 + 0002 | ~5.10 s | 5.06-5.08 s | works |
| 5 | 0001 + 0002 | ~5.07 s | 4.81-4.84 s | works, with tuning |

`patches/0002` returns early if a device is already attached, and re-queues the status
work on the other path that could drop it. The cause is inferred from the code and
these timings. It has not been reproduced on demand, and two good boots are not proof.

This is a bug in the stock driver, so other MT8901 laptops with these amps may hit it.

## Problem 3: the amps run without tuning

The log says `FIRMWARE_MISSING`. linux-firmware had no files for `103c8f22` when
checked on 2026-12-19. Per the kernel's `cs35l56.rst`, untuned amps play at low volume
to protect the speakers, as a mono mix.

HP's SoftPaq sp175087 contains firmware 3.13.5 and one tuning file per amp. Its INF
assigns them to `SUBSYS_8F22103C`. Their internal labels name board 8E73, so HP appears
to reuse that board's tuning. All 26 algorithm blocks in the tuning exist in the
firmware file.

The file name needs two parts that are easy to miss:

1. **Board ID.** This laptop's ACPI tables have no `cirrus,firmware-uid`, and there is
   no PCI audio device to take an ID from. `patches/0003` makes the card driver supply
   `103c:8f22`.
2. **Speaker ID.** The amp driver reads the EFI variable `HPSpeakerID`. Here it is
   `0x30` (`'0'`), which adds `-spkid0`. HP ships a single tuning set for 8F22, so the
   script uses the same files for either ID.

Expected files in `/lib/firmware/updates/cirrus/`:

```
cs35l56-b0-dsp1-misc-103c8f22-spkid0.wmfw
cs35l56-b0-dsp1-misc-103c8f22-spkid0-l0u0.bin    (right)
cs35l56-b0-dsp1-misc-103c8f22-spkid0-l0u1.bin    (left)
```

Our first attempt left out `-spkid0` and did not load. With the names above, both amps
log firmware v3.13.5, their own `.bin` file and `Calibration applied`:

| Amp | Tuning file | Logged tuning ID |
|---|---|---|
| uid 0 (right) | `-l0u0.bin` | PID 0x103135, SID 0x24100a, TID 0x5a0618 |
| uid 1 (left) | `-l0u1.bin` | PID 0x103135, SID 0x24110a, TID 0x5a0618 |

The IDs match the channel versions embedded in HP's files (`103135.24100A.5A0618` for R,
`103135.24110A.5A0618` for L).

## Open questions

- Is the race fix reliable over many boots, and after suspend and resume?
- Do headphones, the headset mic and the internal mics all sound right?

## Upstream

The lasting fix is for patches 0001-0003 (or equivalents) and a 2-amp UCM profile to
go into Ubuntu's packages, and for HP or Cirrus Logic to publish the tuning in
linux-firmware. None of this had been submitted as of 2026-12-19.
