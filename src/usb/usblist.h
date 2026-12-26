// SPDX-FileCopyrightText: 2026 JimKnopfIoT
// SPDX-License-Identifier: GPL-3.0-or-later

// The sandbox of Sailfish OS blocks the netlink socket that libusb needs to
// search for devices. This header is included before every file (-include) and
// swaps the search for one through /dev/bus/usb, so that libftdi and the
// adapters of the desktop project work unchanged.
#ifndef USBLIST_H
#define USBLIST_H
#include <libusb.h>

#ifdef __cplusplus
extern "C" {
#endif
int usblist_init(libusb_context **ctx);
ssize_t usblist_get(libusb_context *ctx, libusb_device ***list);
void usblist_free(libusb_device **list, int unref);
#ifdef __cplusplus
}
#endif

#define libusb_init usblist_init
#define libusb_get_device_list usblist_get
#define libusb_free_device_list usblist_free
#endif
