Name:       harbour-properprobe
%define _buildhost reproducible-builder
Summary:    Watch the pins of running chips over JTAG
Version:    0.6.3
Release:    1
License:    GPLv3+ and LGPLv2+ and LGPLv2
URL:        https://github.com/JimKnopfIoT/harbour-properprobe
Source0:    %{name}-%{version}.tar.bz2
Vendor:     harbour-properprobe contributors
Packager:   harbour-properprobe contributors
Requires:   sailfishsilica-qt5 >= 0.10.9
BuildRequires:  pkgconfig(sailfishapp) >= 1.0.2
BuildRequires:  pkgconfig(libusb-1.0)
BuildRequires:  pkgconfig(Qt5Core)
BuildRequires:  pkgconfig(Qt5Qml)
BuildRequires:  pkgconfig(Qt5Quick)
BuildRequires:  qt5-qttools-linguist
BuildRequires:  desktop-file-utils

%description
Shows the pins of JTAG devices through boundary scan while the board is
running. Works with SEGGER J-Link, Olimex ARM-USB, other FT2232 adapters,
ChipWhisperer Husky, JTAGulator and Raspberry Pi Pico (blueTag) on the USB
port of the phone.

%prep
%setup -q -n %{name}-%{version}

%build
%qmake5 VERSION=%{version}
%make_build

%install
%qmake5_install
desktop-file-install --delete-original --dir %{buildroot}%{_datadir}/applications \
    %{buildroot}%{_datadir}/applications/*.desktop

%post
udevadm control --reload-rules >/dev/null 2>&1 || :
for vendor in 1366 15ba 2b3e 0403 2e8a; do
    udevadm trigger --subsystem-match=usb --attr-match=idVendor=$vendor >/dev/null 2>&1 || :
done
udevadm trigger --subsystem-match=tty >/dev/null 2>&1 || :
systemctl restart sailjaild >/dev/null 2>&1 || :

%postun
[ $1 -ne 0 ] || udevadm control --reload-rules >/dev/null 2>&1 || :

%files
%defattr(644,root,root,755)
%attr(755,root,root) %{_bindir}/%{name}
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png
%config %{_sysconfdir}/udev/rules.d/999-%{name}-usb.rules
