// SPDX-FileCopyrightText: 2026 JimKnopfIoT
// SPDX-License-Identifier: GPL-3.0-or-later

#include "adapters.h"

#include "jlink_adapter.h"

namespace properprobe {

// Only the J-Link here; the desktop version also knows FTDI adapters.
static const AdapterType Jlink{"jlink", "SEGGER J-Link", 0x1366, 0};

std::vector<AdapterType> adapterTypes() { return {Jlink}; }

const AdapterType *findAdapterType(const std::string &id) { return id == Jlink.id ? &Jlink : nullptr; }

std::vector<AdapterInfo> listAdapters()
{
    std::vector<AdapterInfo> out;
    for (const auto &serial : listJlinks())
        out.push_back({Jlink, "J-Link", serial});
    return out;
}

std::unique_ptr<Transport> openAdapter(const std::string &id, const std::string &serial, double hz, double *actual)
{
    if (id != Jlink.id)
        throw TransportError("unknown adapter '" + id + "'");
    return openJlink(serial, hz, actual);
}

} // namespace properprobe
