# SPDX-FileCopyrightText: 2026 JimKnopfIoT
# SPDX-License-Identifier: GPL-3.0-or-later

TARGET = harbour-properprobe
CONFIG += link_pkgconfig sailfishapp warn_on
PKGCONFIG += sailfishapp libusb-1.0
QMAKE_CXXFLAGS += -std=c++2a
QMAKE_CFLAGS += -std=gnu99
LIBS += -lpthread

# Searches for USB devices in a way that the sandbox allows, see the header.
QMAKE_CXXFLAGS += -include $$PWD/src/usb/usblist.h
QMAKE_CFLAGS += -include $$PWD/src/usb/usblist.h

INCLUDEPATH += src/core src/adapters src/app lib/libjaylink lib/libftdi
DEFINES += HAVE_LIBUSB=1 JAYLINK_USB_WITHOUT_NETLINK APP_VERSION=\\\"$$VERSION\\\"
HEADERS += $$files(src/core/*.h) $$files(src/adapters/*.h) $$files(src/app/*.h) src/usb/usblist.h
SOURCES += $$files(src/core/*.cpp) $$files(src/adapters/*.cpp) $$files(src/app/*.cpp) \
    $$files(lib/libjaylink/libjaylink/*.c) lib/libftdi/ftdi.c src/usb/usblist.c

DISTFILES += $$files(qml/*.qml, true) translations/en.ts

SAILFISHAPP_ICONS = 86x86 108x108 128x128 172x172 256x256

# The source language is German. The app loads en.qm itself, because the
# language can be chosen in the settings.
system(lrelease -silent $$PWD/translations/en.ts -qm $$OUT_PWD/en.qm)
qm.files = $$OUT_PWD/en.qm
qm.path = /usr/share/$${TARGET}/translations
qm.CONFIG += no_check_exist
INSTALLS += qm

udev.files = data/999-harbour-properprobe-usb.rules
udev.path = /etc/udev/rules.d
INSTALLS += udev
