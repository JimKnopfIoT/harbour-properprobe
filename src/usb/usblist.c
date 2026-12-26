/* SPDX-FileCopyrightText: 2026 JimKnopfIoT
 * SPDX-License-Identifier: GPL-3.0-or-later */

/* The header is already included with the replacements switched on. */
#undef libusb_init
#undef libusb_get_device_list
#undef libusb_free_device_list

#include <dirent.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

int usblist_init(libusb_context **ctx)
{
    libusb_set_option(NULL, LIBUSB_OPTION_NO_DEVICE_DISCOVERY); /* for all contexts from now on */
    return libusb_init(ctx);
}

static libusb_device *look(libusb_context *ctx, const char *path)
{
    libusb_device_handle *handle;
    libusb_device *dev = NULL;
    const int fd = open(path, O_RDWR | O_CLOEXEC);
    if (fd < 0)
        return NULL; /* not one of ours, the udev rule names those */
    if (libusb_wrap_sys_device(ctx, (intptr_t)fd, &handle) == LIBUSB_SUCCESS) {
        dev = libusb_ref_device(libusb_get_device(handle));
        libusb_close(handle);
    }
    close(fd);
    return dev;
}

ssize_t usblist_get(libusb_context *ctx, libusb_device ***out)
{
    static const char root[] = "/dev/bus/usb";
    size_t n = 0, room = 16;
    libusb_device **list = calloc(room, sizeof *list);
    DIR *buses = opendir(root);
    struct dirent *b, *d;
    char path[PATH_MAX];

    if (!list) {
        if (buses)
            closedir(buses);
        return LIBUSB_ERROR_NO_MEM;
    }
    while (buses && (b = readdir(buses))) {
        DIR *bus;
        if (b->d_name[0] == '.')
            continue;
        snprintf(path, sizeof path, "%s/%s", root, b->d_name);
        bus = opendir(path);
        while (bus && (d = readdir(bus))) {
            libusb_device *dev;
            if (d->d_name[0] == '.')
                continue;
            snprintf(path, sizeof path, "%s/%s/%s", root, b->d_name, d->d_name);
            dev = look(ctx, path);
            if (!dev)
                continue;
            if (n + 1 == room) { /* the last one stays NULL */
                libusb_device **more = realloc(list, 2 * room * sizeof *list);
                if (!more) {
                    libusb_unref_device(dev);
                    break;
                }
                list = more;
                room *= 2;
            }
            list[n++] = dev;
            list[n] = NULL;
        }
        if (bus)
            closedir(bus);
    }
    if (buses)
        closedir(buses);
    *out = list;
    return (ssize_t)n;
}

void usblist_free(libusb_device **list, int unref)
{
    size_t i;
    if (!list)
        return;
    for (i = 0; unref && list[i]; ++i)
        libusb_unref_device(list[i]);
    free(list);
}
