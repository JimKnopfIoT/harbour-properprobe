# ProperProbe for Sailfish OS

Watch the pins of running chips over JTAG, with a SEGGER J-Link on the USB port
of the phone. ProperProbe uses boundary scan: it shows the levels of all pins
of a chip live, without probes and without disturbing the board. Made for slow
signals such as power-up sequences, resets, buttons and status lines.

<table>
  <tr>
    <td width="60%"><a href="media/setup.jpg"><img src="media/setup.jpg" alt="Phone, J-Link and soldering station"></a></td>
    <td width="40%"><a href="media/setup-chip.jpg"><img src="media/setup-chip.jpg" alt="The chip view on the phone"></a></td>
  </tr>
  <tr>
    <td>The phone records a soldering station through a J-Link</td>
    <td>The pins of its microcontroller, live</td>
  </tr>
</table>

This is the phone version of [ProperProbe](https://github.com/JimKnopfIoT/properprobe),
a Linux desktop program. Both share the same measuring core. Only the desktop
program can also drive pins (EXTEST), jump between edges and show all chips of
a chain side by side; the phone version watches only.

> **Early version.** Tested with a J-Link and an STM32F1. The pages for
> queries and I²C have not been tested on hardware yet.

## Screenshots

Recorded on a soldering station with an STM32F1, through a J-Link. The interface
is shown in German; English is available as well.

<table>
  <tr>
    <td width="33%"><a href="media/main.jpg"><img src="media/main.jpg" alt="Start page"></a></td>
    <td width="33%"><a href="media/pins.jpg"><img src="media/pins.jpg" alt="Pins"></a></td>
    <td width="33%"><a href="media/waves.jpg"><img src="media/waves.jpg" alt="Waveforms"></a></td>
  </tr>
  <tr>
    <td>Connected, the chain with its two parts</td>
    <td>All pins with live levels and change counters</td>
    <td>Waveforms of the selected pins</td>
  </tr>
  <tr>
    <td><a href="media/chip.jpg"><img src="media/chip.jpg" alt="Chip view"></a></td>
    <td><a href="media/jtag.jpg"><img src="media/jtag.jpg" alt="JTAG traffic"></a></td>
    <td><a href="media/line.jpg"><img src="media/line.jpg" alt="Single line"></a></td>
  </tr>
  <tr>
    <td>The chip from above, filled means high</td>
    <td>The JTAG traffic while connecting</td>
    <td>One line sampled fast: too fast to read here</td>
  </tr>
</table>

## Features

- Detects the JTAG chain and assigns BSDL files from *Documents* or *Downloads*
  by IDCODE and by the length of the boundary register, measured on the chip
- Pin list with live levels, search with wildcards and change counters
- Waveforms with two cursors, view of the chip from above
- Samples a single line much faster and shows its clock rate, pulse lengths or
  UART data
- Recognises by itself what moving pins carry: clock, UART, I²C or a fast
  signal (can be switched off in the settings)
- Records I²C messages, also from the moment the board is switched on. The
  J-Link samples slowly: enough for buses up to about 10 kHz, not for the usual
  100 kHz
- Queries an STM32F1: read protection (RDP), memory map and a dump of flash,
  RAM or option bytes, saved to *Documents*
- Shows the JTAG traffic, with the changed digits of every scan marked
- Reconnects by itself when the board loses power or the cable is unplugged
- German and English

ProperProbe only loads the `SAMPLE` and `BYPASS` instructions, so it never drives
pins. The one exception is the query of an STM32F1: it switches on the debug port
of the chip, and with active read protection the chip then locks its flash, also
for its own program. The device may hang until it is switched off and on again,
with its outputs as they were. Disconnect heaters, motors and the like before.
The app asks before every check.

## Install

Download the RPM from the
[releases](https://github.com/JimKnopfIoT/harbour-properprobe/releases) and
install it on the phone:

    pkcon install-local harbour-properprobe-*.aarch64.rpm

The package adds a udev rule, so that the app may open the J-Link inside the
Sailfish OS sandbox. Plug in the J-Link after the installation.

Copy the BSDL files of your chips to *Documents* or *Downloads*. You get them
from the chip manufacturer or from [bsdl.info](https://bsdl.info). Take care to
pick exactly the right chip family: different ones can share an IDCODE.

## Build

Needs the [Sailfish OS SDK](https://docs.sailfishos.org/Tools/Sailfish_SDK/).

    mb2 --target SailfishOS-5.0.0.62-aarch64 build

The RPM is then in `RPMS/`.

## License

GPL-3.0-or-later, see [LICENSE](LICENSE). Contains libjaylink 0.5.0
(LGPL-2.1-or-later) in `lib/libjaylink`, changed to find the J-Link without
netlink sockets, see `lib/libjaylink/CHANGES-properprobe.txt`.

LLM assisted development
