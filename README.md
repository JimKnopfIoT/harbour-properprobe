# ProperProbe for Sailfish OS

Watch the pins of running chips over JTAG, with an adapter on the USB port of
the phone. ProperProbe uses boundary scan: it shows the levels of all pins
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

- **For Sailfish OS:** here
- **For Linux:** [properprobe](https://github.com/JimKnopfIoT/properprobe), the
  desktop program

Both share the same core and have the same functions.

> **Early version.** Tested with five adapters, see below, but only with an
> STM32F1. The Raspberry Pi Pico is the newest and least tested.

## Adapters

| Adapter | Tested on the phone | Samples per second | Remarks |
| --- | --- | --- | --- |
| SEGGER J-Link | yes | about 840 to 1900 | |
| Olimex ARM-USB-TINY-H | yes | not measured | ARM-USB-TINY and ARM-USB-OCD(-H) should work as well |
| ChipWhisperer Husky | yes | not measured | Needs `bitstream.bit` from the ChipWhisperer software 7 (folder `hardware/firmware/cwhusky`) in Documents or Downloads. Does not work with firmware 1.8.0, see the [desktop program](https://github.com/JimKnopfIoT/properprobe#adapters) |
| Raspberry Pi Pico with [blueTag](https://github.com/Aodrulez/blueTag) | yes | not measured | Finds JTAG and SWD pins on GP0 to GP15, 3.3 V only, then works as an adapter. Finding a UART needs [extended firmware](https://github.com/JimKnopfIoT/blueTag/tree/uart-scan) |
| JTAGulator | yes | about 22 | Finds the pins of an unknown connector, then also works as an adapter |
| TIAO TUMPA, other FT2232 boards | no | | |

All with an STM32F103RB. The desktop program reaches about 3300 to 3700 samples
per second with a J-Link or Olimex, 700 to 880 with a Husky and 830 to 920 with a
Pico.

## Screenshots

An STM32F103RB, read through a JTAGulator and a Raspberry Pi Pico. The interface is
available in English and German.

<table>
  <tr>
    <td width="25%"><a href="media/main.jpg"><img src="media/main.jpg" alt="Start page"></a></td>
    <td width="25%"><a href="media/pico.jpg"><img src="media/pico.jpg" alt="JTAG found with a Pico"></a></td>
    <td width="25%"><a href="media/jtagulator.jpg"><img src="media/jtagulator.jpg" alt="JTAG found with a JTAGulator"></a></td>
    <td width="25%"><a href="media/chip.jpg"><img src="media/chip.jpg" alt="Chip view"></a></td>
  </tr>
  <tr>
    <td>Start page with a Raspberry Pi Pico</td>
    <td>JTAG found, and where the wires are</td>
    <td>The same with a JTAGulator, and how to move to a faster adapter</td>
    <td>The chip from above, filled means high</td>
  </tr>
  <tr>
    <td width="25%"><a href="media/waves.jpg"><img src="media/waves.jpg" alt="Waveforms"></a></td>
    <td width="25%"><a href="media/jtag.jpg"><img src="media/jtag.jpg" alt="JTAG traffic"></a></td>
    <td width="25%"><a href="media/queries.jpg"><img src="media/queries.jpg" alt="Queries"></a></td>
    <td width="25%"><a href="media/red-section.jpg"><img src="media/red-section.jpg" alt="Red section"></a></td>
  </tr>
  <tr>
    <td>Waveforms of a blinking pin</td>
    <td>The JTAG traffic, changed digits in orange</td>
    <td>Read protection, memory map and a dump of the RAM</td>
    <td>The red section: a halted program and its registers</td>
  </tr>
</table>

## Features

- Detects the JTAG chain and assigns BSDL files from *Documents* or *Downloads*
  by IDCODE and by the length of the boundary register, measured on the chip
- Pin list with live levels, search with wildcards and change counters
- Waveforms of pins and buses with two cursors, jumps from edge to edge and a
  trigger on levels, edges and bus values
- View of one chip or all chips from above
- Reads from an STM32F1 what its program uses each pin for
- Finds JTAG, SWD and UART on an unknown connector with a JTAGulator or a
  Raspberry Pi Pico, shows how to connect an adapter there, and has a terminal for the UART
- New firmware for JTAGulator, Husky and Raspberry Pi Pico
- Saves projects and exports recordings as VCD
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

### What changes the device

Without the red section ProperProbe only watches. Everything that changes the
connected device is red, has a warning sign and asks first: driving pins
(EXTEST), halting or resetting the processor of an STM32F1, and running a program
from its RAM. ProperProbe does not write to the flash of the device. Disconnect
heaters, motors, power supplies and the like before.

Queries and pin functions of an STM32F1 write nothing, but switch on the debug
port of the chip. With active read protection the chip then locks its flash, also
for its own program. The device may hang until it is switched off and on again,
with its outputs as they were. The app asks before that, too.

## Install

Download the RPM from the
[releases](https://github.com/JimKnopfIoT/harbour-properprobe/releases) and
install it on the phone:

    pkcon install-local harbour-properprobe-*.aarch64.rpm

The package adds a udev rule, so that the app may open the adapters inside
the Sailfish OS sandbox. Plug in the adapter after the installation.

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
netlink sockets, see `lib/libjaylink/CHANGES-properprobe.txt`, and an unchanged
libftdi 1.5 (LGPL-2.1-only) in `lib/libftdi`.

LLM assisted development
