// SPDX-FileCopyrightText: 2026 JimKnopfIoT
// SPDX-License-Identifier: GPL-3.0-or-later

#include "probe.h"

#include "adapters.h"
#include "demoboard.h"
#include "match.h"
#include "traffic.h"

#include <QCoreApplication>
#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QLocale>
#include <QRegularExpression>
#include <QStandardPaths>

#include <algorithm>
#include <map>

using namespace properprobe;

namespace {

// Runs f in the thread of `context`. Qt 5.6 has no invokeMethod for functors.
template <typename F> void later(QObject *context, F f)
{
    QObject source;
    QObject::connect(&source, &QObject::destroyed, context, std::move(f), Qt::QueuedConnection);
}

QString hex(uint32_t v) { return "0x" + QString::number(v, 16).rightJustified(8, '0').toUpper(); }

// The core reports in plain English; gives a clearer text in the chosen language.
QString readable(const std::string &s)
{
    static const std::pair<const char *, const char *> table[] = {
        {"TDO is always 0", QT_TRANSLATE_NOOP("Probe", "TDO ist immer 0: Board ohne Strom oder TDO nicht verbunden")},
        {"TDO is always 1", QT_TRANSLATE_NOOP("Probe", "TDO ist immer 1: kein Chip antwortet")},
        {"no end of chain", QT_TRANSLATE_NOOP("Probe", "Kein Ende der Kette gefunden, Signale vermutlich gestört")},
        {"unexpected data after", QT_TRANSLATE_NOOP("Probe", "Störungen auf der Kette, TCK verringern oder Kabel prüfen")},
        {"a device reset its TAP", QT_TRANSLATE_NOOP("Probe", "Ein Chip hat sich zurückgesetzt, SAMPLE wurde neu geladen")},
        {"IR lengths add up", QT_TRANSLATE_NOOP("Probe", "IR-Längen passen nicht zur Kette: falsche BSDL-Datei?")},
        {"IR length of device", QT_TRANSLATE_NOOP("Probe", "Für mehrere Chips fehlt die BSDL-Datei")},
        {"no device with a usable", QT_TRANSLATE_NOOP("Probe", "Noch keinem Chip ist eine BSDL-Datei zugeordnet")},
        {"target has no supply", QT_TRANSLATE_NOOP("Probe", "Das Board hat keine Spannung (VTref am J-Link)")},
        {"no such J-Link", QT_TRANSLATE_NOOP("Probe", "Kein J-Link gefunden")},
        {"chain changed", QT_TRANSLATE_NOOP("Probe", "Die Kette hat sich geändert")},
    };
    for (const auto &row : table)
        if (s.rfind(row.first, 0) == 0)
            return Probe::tr(row.second);
    return QString::fromStdString(s);
}

QStringList bsdlPaths()
{
    QStringList found;
    for (auto where : {QStandardPaths::DocumentsLocation, QStandardPaths::DownloadLocation}) {
        QDirIterator it(QStandardPaths::writableLocation(where), {"*.bsd", "*.bsdl", "*.bsm"}, QDir::Files,
                        QDirIterator::Subdirectories);
        for (int n = 0; it.hasNext() && n < 2000; ++n)
            found << it.next();
    }
    found.sort(Qt::CaseInsensitive);
    found.removeDuplicates();
    return found;
}

std::shared_ptr<const Bsdl> load(const QString &file)
{
    return std::make_shared<Bsdl>(loadBsdl(QFile::encodeName(file).toStdString()));
}

} // namespace

PinModel::PinModel(Probe *p) : QAbstractListModel(p), probe_(p) {}

int PinModel::rowCount(const QModelIndex &parent) const { return parent.isValid() ? 0 : int(pins.size()); }

QHash<int, QByteArray> PinModel::roleNames() const
{
    return {{NameRole, "name"}, {DetailRole, "detail"}, {LevelRole, "level"}, {DrivenRole, "driven"},
            {WaveRole, "wave"}, {ChangesRole, "changes"}, {EntryRole, "entry"}, {FoundRole, "found"}};
}

QVariant PinModel::data(const QModelIndex &i, int role) const
{
    if (!i.isValid() || i.row() >= int(pins.size()))
        return {};
    const PinEntry &p = pins[size_t(i.row())];
    switch (role) {
    case NameRole: return p.name();
    case DetailRole: {
        QStringList n;
        for (const std::string &s : p.map.pins)
            n << QString::fromStdString(s);
        QString s = n.isEmpty() ? QString() : tr("Pin %1").arg(n.join(", "));
        if (probe_->devices().size() > 1)
            s = tr("Chip %1").arg(p.device) + (s.isEmpty() ? s : "  ·  " + s);
        const QString f = probe_->signalName(i.row());
        return f.isEmpty() ? s : f + "  ·  " + s;
    }
    case LevelRole: {
        const Level l = probe_->level(i.row());
        return l == Level::Gap ? "?" : isHigh(l) ? "1" : isLow(l) ? "0" : "Z";
    }
    case DrivenRole: return probe_->driven(i.row());
    case WaveRole: return probe_->hasWave(i.row());
    case ChangesRole: return double(probe_->changes(i.row()));
    case EntryRole: return i.row();
    case FoundRole: return p.finding.kind != Survey::Finding::None;
    }
    return {};
}

void PinModel::reset(std::vector<PinEntry> p)
{
    beginResetModel();
    pins = std::move(p);
    endResetModel();
}

void PinModel::touchAll()
{
    if (!pins.empty())
        emit dataChanged(index(0), index(int(pins.size()) - 1));
}

PinFilter::PinFilter(PinModel *m) : QSortFilterProxyModel(m)
{
    setSourceModel(m);
    connect(m, &QAbstractItemModel::modelReset, this, &PinFilter::totalChanged);
}

void PinFilter::setText(const QString &t)
{
    text_ = t;
    invalidateFilter();
    emit filterChanged();
}

void PinFilter::setActiveOnly(bool on)
{
    active_ = on;
    invalidateFilter();
    emit filterChanged();
}

// Parts are separated by |, * stands for any text. A number finds the pin.
bool PinFilter::filterAcceptsRow(int row, const QModelIndex &) const
{
    const QModelIndex i = sourceModel()->index(row, 0);
    if (active_ && i.data(PinModel::ChangesRole).toDouble() == 0)
        return false;
    const QString name = i.data(PinModel::NameRole).toString();
    bool any = false;
    for (const QString &part : text_.split('|')) {
        const QString w = part.trimmed();
        if (w.isEmpty())
            continue;
        any = true;
        if (!w.contains('*') && name.contains(w, Qt::CaseInsensitive))
            return true;
        QStringList pieces;
        for (const QString &s : w.split('*'))
            pieces << QRegularExpression::escape(s);
        if (QRegularExpression("\\A(?:" + pieces.join(".*") + ")\\z", QRegularExpression::CaseInsensitiveOption)
                .match(name).hasMatch())
            return true;
        for (const std::string &n : static_cast<PinModel *>(sourceModel())->pins[size_t(row)].map.pins)
            if (w.compare(QString::fromStdString(n), Qt::CaseInsensitive) == 0)
                return true;
    }
    return !any;
}

Probe::Probe(const QString &translations, QObject *parent)
    : QObject(parent),
      settings_(QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation) + "/settings.conf", QSettings::IniFormat),
      translations_(translations), model_(this), filter_(&model_)
{
    useLanguage(savedLanguage());
    setStatus(tr("Bereit"));
    worker_.setSurveying(surveying());
    timer_.setInterval(50);
    connect(&timer_, &QTimer::timeout, this, &Probe::tick);
    lookTimer_.setInterval(1500);
    connect(&lookTimer_, &QTimer::timeout, this, &Probe::look);
    lookTimer_.start();
    reconnectTimer_.setInterval(1000);
    connect(&reconnectTimer_, &QTimer::timeout, this, &Probe::reconnect);
    look();
}

void Probe::useLanguage(const QString &code)
{
    const QString now = !code.isEmpty() ? code : QLocale::system().language() == QLocale::German ? "de" : "en";
    if (now == language_)
        return;
    QCoreApplication::removeTranslator(&translator_);
    if (now != "de" && translator_.load(translations_ + "/" + now + ".qm"))
        QCoreApplication::installTranslator(&translator_);
    language_ = now;
    if (state_ == "idle")
        setStatus(tr("Bereit"));
    emit devicesChanged();
    emit languageChanged();
}

void Probe::chooseLanguage(const QString &code)
{
    settings_.setValue("language", code);
    useLanguage(code);
}

void Probe::setFrequency(int kHz)
{
    settings_.setValue("frequency", kHz);
    emit frequencyChanged();
}

void Probe::setState(const QString &s)
{
    if (s == state_)
        return;
    state_ = s;
    emit stateChanged();
}

void Probe::setStatus(const QString &s)
{
    if (s == status_)
        return;
    status_ = s;
    emit statusChanged();
}

void Probe::look()
{
    bool found = false;
    const QDir usb("/sys/bus/usb/devices");
    for (const QString &d : usb.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        QFile f(usb.filePath(d) + "/idVendor");
        if (f.open(QIODevice::ReadOnly) && f.readAll().trimmed() == "1366")
            found = true;
    }
    if (found == present_)
        return;
    present_ = found;
    emit presentChanged();
}

QVariantList Probe::devices() const
{
    QVariantList l;
    for (const DeviceInfo &d : devices_) {
        QStringList packages;
        if (d.bsdl)
            for (const auto &p : d.bsdl->packages)
                packages << QString::fromStdString(p.first);
        l << QVariantMap{{"packages", packages},
                         {"package", d.bsdl ? QString::fromStdString(choosePackage(*d.bsdl, d.package.toStdString())) : QString()},
                         {"idcode", d.idcode ? hex(*d.idcode) : tr("ohne IDCODE")},
                         {"irLength", d.irLength},
                         {"debugPort", d.idcode && isArmDebugPort(*d.idcode)},
                         {"name", d.bsdl ? QString::fromStdString(d.bsdl->entity) : QString()},
                         {"file", QFileInfo(d.file).fileName()}};
    }
    return l;
}

Probe::Opener Probe::jlinkOpener() const
{
    const double hz = frequency() * 1000.0;
    return [hz] { return openAdapter("jlink", {}, hz); };
}

void Probe::connectJlink() { connectChain(jlinkOpener(), false); }

void Probe::openDemo()
{
    connectChain([this]() -> std::unique_ptr<Transport> {
        auto board = std::make_unique<DemoBoard>();
        DemoBoard *b = board.get();
        // open() clears the clock, so it is set in a task of its own.
        worker_.post([this, b] {
            if (worker_.chain())
                worker_.setDemoClock([b](double t) { b->setTime(t); });
        });
        return board;
    }, true);
}

void Probe::connectChain(Opener open, bool demo)
{
    if (state_ == "busy")
        return;
    disconnectAll();
    demo_ = demo;
    setState("busy");
    setStatus(tr("Suche Kette …"));
    const int generation = ++generation_;
    worker_.post([=, this] {
        Result r;
        try {
            worker_.open(open());
            Chain &chain = *worker_.chain();
            chain.detect();
            std::vector<BsdlList> lists(chain.devices().size());
            std::vector<QStringList> names(lists.size());
            const QStringList files = demo ? QStringList() : bsdlPaths();
            static const DemoBoard board;
            for (size_t i = 0; i < lists.size(); ++i) {
                DeviceInfo info;
                info.idcode = chain.devices()[i].idcode;
                r.devices.push_back(info);
                if (demo)
                    lists[i].push_back(board.bsdl()[i]);
                for (const QString &f : files)
                    try {
                        const auto b = load(f);
                        if (info.idcode && b->matchesIdcode(*info.idcode)) {
                            lists[i].push_back(b);
                            names[i] << f;
                        }
                    } catch (const BsdlError &) { // other files in the folder do not matter
                    }
            }
            const auto matches = matchBsdl(chain, lists);
            for (size_t i = 0; i < matches.size(); ++i) {
                const BsdlMatch &m = matches[i];
                if (m.index >= 0) {
                    r.devices[i].bsdl = lists[i][size_t(m.index)];
                    r.devices[i].file = names[i].value(m.index);
                }
                r.devices[i].irLength = chain.devices()[i].irLength;
                if (m.status == MatchStatus::Several)
                    r.note = tr("Chip %1: mehrere BSDL-Dateien passen, bitte das Gehäuse prüfen").arg(i);
                else if (m.status == MatchStatus::Wrong)
                    r.note = tr("Chip %1: BSDL-Datei passt nicht, der Chip hat eine andere Zellenzahl").arg(i);
                else if (m.status == MatchStatus::Conflict)
                    r.note = tr("Chip %1: BSDL-Dateien widersprechen sich, bitte selbst wählen").arg(i);
            }
        } catch (const std::exception &e) {
            r.error = readable(e.what());
            worker_.close();
        }
        later(this, [=, this] {
            if (generation == generation_)
                connected(r);
        });
    });
}

void Probe::connected(const Result &r)
{
    if (!r.error.isEmpty()) {
        demo_ = false;
        setState("idle");
        setStatus(r.error);
        return;
    }
    devices_ = r.devices;
    rebuildPins();
    emit devicesChanged();
    setState("ready");
    if (demo_)
        for (int i = 0; i < int(model_.pins.size()); ++i)
            if (QRegularExpression("^(P[0-9].*_(EN|OK)|SOC_RESET_N|LED_HEARTBEAT|FAN_TACH|BOOT_DONE|SPI_.*|UART_TX)$")
                    .match(model_.pins[size_t(i)].name()).hasMatch())
                toggleWave(i);
    if (!model_.pins.empty())
        start();
    else
        setStatus(tr("Noch keinem Chip ist eine BSDL-Datei zugeordnet"));
    if (!r.note.isEmpty())
        setStatus(r.note);
}

void Probe::disconnectAll()
{
    busLog_.cancel(); // it may keep the worker waiting
    watchLine(-1);
    ++generation_;
    reconnectTimer_.stop();
    reconnecting_ = false;
    worker_.setRunning(false);
    worker_.post([this] { worker_.close(); });
    timer_.stop();
    running_ = false;
    rate_ = 0;
    demo_ = false;
    devices_.clear();
    rebuildPins();
    emit devicesChanged();
    setState("idle");
    setStatus(tr("Nicht verbunden"));
    emit stateChanged();
}

// The adapter disappeared while recording: the recording stays and goes on
// with the same clock as soon as the same chips answer again.
void Probe::reconnect()
{
    if (reconnecting_)
        return;
    reconnecting_ = true;
    const int generation = generation_;
    std::vector<std::shared_ptr<const Bsdl>> files;
    std::vector<std::optional<uint32_t>> ids;
    for (const DeviceInfo &d : devices_) {
        files.push_back(d.bsdl);
        ids.push_back(d.idcode);
    }
    const Opener open = jlinkOpener();
    worker_.post([=, this] {
        QString error;
        try {
            worker_.close(); // the old handle must go first
            worker_.open(open());
            Chain &chain = *worker_.chain();
            chain.detect();
            bool same = chain.devices().size() == ids.size();
            for (size_t i = 0; same && i < ids.size(); ++i)
                same = chain.devices()[i].idcode == ids[i];
            if (!same)
                throw ChainError("chain changed");
            for (size_t i = 0; i < files.size(); ++i)
                chain.assign(i, files[i]);
        } catch (const std::exception &e) {
            error = readable(e.what());
            worker_.close();
        }
        later(this, [=, this] {
            if (generation != generation_)
                return;
            reconnecting_ = false;
            if (!running_ || state_ != "unplugged")
                return; // stopped meanwhile
            if (!error.isEmpty())
                return setStatus(present_ ? error : tr("J-Link getrennt, warte auf ihn"));
            reconnectTimer_.stop();
            worker_.setRunning(true);
            setState("running");
            setStatus(tr("Aufzeichnung läuft"));
        });
    });
}

void Probe::rebuildPins()
{
    queries_.reset();
    busLog_.reset();
    QStringList shown;
    for (int w : waves_)
        shown << pin(w).key();
    waves_.clear();
    capture_.removeTracks();
    worker_.restartTime();
    std::vector<PinEntry> pins;
    for (size_t d = 0; d < devices_.size(); ++d) {
        if (!devices_[d].bsdl)
            continue;
        const std::string scope = "dev" + std::to_string(d);
        for (PinMap &m : buildPinMap(*devices_[d].bsdl, devices_[d].package.toStdString())) {
            if (!m.observable())
                continue;
            PinEntry p;
            p.device = int(d);
            p.map = std::move(m);
            if (p.map.inputCell >= 0)
                p.inTrack = capture_.addTrack(scope, p.map.port + "_i");
            if (p.map.outputCell >= 0)
                p.outTrack = capture_.addTrack(scope, p.map.port + "_o");
            pins.push_back(std::move(p));
        }
    }
    for (const QString &key : shown)
        for (size_t i = 0; i < pins.size(); ++i)
            if (pins[i].key() == key)
                waves_.push_back(int(i));
    model_.reset(std::move(pins));
    std::vector<Survey::Pin> cells;
    for (const PinEntry &p : model_.pins)
        cells.push_back(cellOf(p));
    worker_.setSurveyPins(std::move(cells), frequency() * 1000.0);
    emit pinsReset();
    emit wavesChanged();
    emit cleared();
    emit ticked();
}

void Probe::start()
{
    if (!connected() || running_)
        return;
    if (model_.pins.empty())
        return setStatus(tr("Zuerst einem Chip eine BSDL-Datei zuordnen"));
    if (capture_.full())
        return setStatus(tr("Speicher voll, bitte Aufzeichnung löschen"));
    for (PinEntry &p : model_.pins)
        p.known = false; // record every value again after the pause
    running_ = true;
    rateSamples_ = 0;
    rateTimer_.start();
    worker_.setRunning(true);
    timer_.start();
    state_ = "running";
    emit stateChanged();
    setStatus(tr("Aufzeichnung läuft"));
}

void Probe::stop()
{
    if (!running_)
        return;
    worker_.setRunning(false);
    tick();
    timer_.stop();
    reconnectTimer_.stop(); // tick() may have started it
    running_ = false;
    rate_ = 0;
    state_ = "ready";
    emit stateChanged();
    setStatus(tr("Angehalten"));
    emit ticked();
}

void Probe::clear()
{
    capture_.clear();
    worker_.restartTime();
    for (PinEntry &p : model_.pins)
        p.known = false;
    model_.touchAll();
    emit cleared();
    emit ticked();
}

void Probe::tick()
{
    const Worker::Update u = worker_.take();
    std::vector<bool> changed(model_.pins.size(), false);
    for (const Worker::Frame &f : u.frames) {
        if (f.gap) {
            capture_.gap(f.time);
            if (!u.running && !u.failed && &f == &u.frames.back())
                continue; // only paused: keep showing the last values
            for (size_t i = 0; i < changed.size(); ++i) {
                model_.pins[i].known = false;
                changed[i] = true;
            }
            continue;
        }
        if (f.boundary.size() != devices_.size())
            continue; // taken before the devices changed
        for (size_t i = 0; i < model_.pins.size(); ++i) {
            PinEntry &p = model_.pins[i];
            const auto &bsdl = devices_[size_t(p.device)].bsdl;
            const Bits &bits = f.boundary[size_t(p.device)];
            if (!bsdl || bits.size() != bsdl->cells.size())
                continue;
            const PinState s = decodePin(*bsdl, p.map, bits);
            if (p.known && s == p.state)
                continue;
            p.state = s;
            p.known = true;
            changed[i] = true;
            if (p.inTrack >= 0)
                capture_.set(p.inTrack, f.time, *s.input ? Level::High : Level::Low);
            if (p.outTrack >= 0)
                capture_.set(p.outTrack, f.time, toLevel(s.output));
        }
    }
    if (u.findings.size() == model_.pins.size())
        for (size_t i = 0; i < changed.size(); ++i)
            if (!(model_.pins[i].finding == u.findings[i])) {
                model_.pins[i].finding = u.findings[i];
                changed[i] = true;
            }
    for (size_t i = 0; i < changed.size(); ++i)
        if (changed[i])
            model_.touch(int(i));
    if (!running_)
        return;
    if (u.time >= 0)
        capture_.extend(u.time);
    rateSamples_ += u.samples;
    if (rateTimer_.elapsed() >= 500) {
        rate_ = double(rateSamples_) * 1000.0 / double(rateTimer_.restart());
        rateSamples_ = 0;
    }
    if (u.failed && state_ != "unplugged") {
        rate_ = 0;
        setState("unplugged");
        setStatus(tr("J-Link getrennt, warte auf ihn"));
        reconnectTimer_.start();
    } else if (state_ != "unplugged" && u.time >= 0) {
        if ((state_ == "running") != u.live) {
            setState(u.live ? "running" : "lost");
            if (u.live)
                setStatus(tr("Aufzeichnung läuft"));
        }
        if (!u.message.empty() && !u.live)
            setStatus(readable(u.message));
    }
    if (capture_.full()) {
        stop();
        setStatus(tr("Speicher voll, Aufzeichnung angehalten"));
    }
    emit ticked();
}

bool Probe::hasWave(int pin) const { return std::find(waves_.begin(), waves_.end(), pin) != waves_.end(); }

int Probe::track(int i) const { return pin(i).inTrack >= 0 ? pin(i).inTrack : pin(i).outTrack; }

Level Probe::level(int i) const
{
    const PinEntry &p = pin(i);
    if (!p.known)
        return Level::Gap;
    return p.inTrack >= 0 ? (*p.state.input ? Level::High : Level::Low) : toLevel(p.state.output);
}

bool Probe::driven(int i) const
{
    const PinEntry &p = pin(i);
    if (!p.known || p.outTrack < 0)
        return false;
    const Level l = toLevel(p.state.output);
    return isHigh(l) || isLow(l);
}

uint64_t Probe::changes(int i) const { return capture_.tracks().at(size_t(track(i))).transitions; }

void Probe::toggleWave(int i)
{
    if (i < 0 || i >= int(model_.pins.size()))
        return;
    const auto it = std::find(waves_.begin(), waves_.end(), i);
    if (it == waves_.end())
        waves_.push_back(i);
    else
        waves_.erase(it);
    model_.touch(i);
    emit wavesChanged();
}

void Probe::clearWaves()
{
    waves_.clear();
    model_.touchAll();
    emit wavesChanged();
}

QVariantList Probe::bsdlFiles() const
{
    QVariantList l;
    const QString home = QDir::homePath() + "/";
    for (const QString &f : bsdlPaths()) {
        QString folder = QFileInfo(f).path();
        if (folder.startsWith(home))
            folder.remove(0, home.size());
        l << QVariantMap{{"path", f}, {"name", QFileInfo(f).fileName()}, {"folder", folder}};
    }
    return l;
}

void Probe::assignBsdl(int device, const QString &file)
{
    if (device < 0 || device >= int(devices_.size()) || !connected() || demo_)
        return;
    std::shared_ptr<const Bsdl> b;
    try {
        b = load(file);
    } catch (const BsdlError &e) {
        return setStatus(tr("BSDL-Datei nicht lesbar: %1").arg(QString::fromStdString(e.what())));
    }
    const auto &idcode = devices_[size_t(device)].idcode;
    if (idcode && !b->isForChip(*idcode))
        return setStatus(tr("%1 gehört nicht zu Chip %2, die Kennung (IDCODE) ist eine andere").arg(QFileInfo(file).fileName()).arg(device));
    const bool wasRunning = running_;
    stop();
    std::vector<std::shared_ptr<const Bsdl>> before;
    for (const DeviceInfo &d : devices_)
        before.push_back(d.bsdl);
    std::vector<BsdlList> lists;
    for (const DeviceInfo &d : devices_)
        lists.push_back(d.bsdl ? BsdlList{d.bsdl} : BsdlList{});
    lists[size_t(device)] = {b};
    const int generation = generation_;
    setStatus(tr("Prüfe BSDL-Datei …"));
    worker_.post([=, this] {
        QString error;
        std::vector<int> lengths;
        try {
            if (!worker_.chain())
                throw TransportError("no such J-Link");
            Chain &chain = *worker_.chain();
            if (chain.devices().size() != lists.size())
                throw ChainError("chain changed");
            const BsdlMatch m = matchBsdl(chain, lists)[size_t(device)];
            // Without all instruction lengths nothing can be measured yet.
            const bool complete = std::all_of(chain.devices().begin(), chain.devices().end(),
                                              [](const Device &d) { return d.irLength > 0; });
            if (m.status == MatchStatus::Wrong)
                error = tr("Chip %1: BSDL-Datei passt nicht, der Chip hat eine andere Zellenzahl").arg(device);
            else if (!m.measured && complete)
                error = tr("Chip %1: BSDL-Datei passt nicht zur Kette").arg(device);
            if (!error.isEmpty()) // go on with the old file
                for (size_t i = 0; i < before.size(); ++i)
                    chain.assign(i, before[i]);
            for (const Device &d : chain.devices())
                lengths.push_back(d.irLength);
        } catch (const std::exception &e) {
            error = readable(e.what());
        }
        later(this, [=, this] {
            if (generation != generation_)
                return;
            if (!error.isEmpty()) {
                if (wasRunning)
                    start();
                return setStatus(error);
            }
            DeviceInfo &d = devices_[size_t(device)];
            d.bsdl = b;
            d.file = file;
            d.package.clear();
            for (size_t i = 0; i < lengths.size(); ++i)
                devices_[i].irLength = lengths[i];
            rebuildPins();
            emit devicesChanged();
            start();
        });
    });
}

QString Probe::pinFunction(int i) const
{
    if (i < 0 || i >= pinCount() || !devices_[size_t(pin(i).device)].bsdl)
        return {};
    return QString::fromStdString(properprobe::pinFunction(devices_[size_t(pin(i).device)].bsdl->entity, pin(i).map.port));
}

int Probe::findPin(const QString &name) const
{
    for (int i = 0; i < pinCount(); ++i)
        if (pin(i).name() == name)
            return i;
    return -1;
}

void Probe::watchLine(int i)
{
    int cell = -1, device = 0;
    if (i >= 0 && i < pinCount()) {
        const PinEntry &p = pin(i);
        device = p.device;
        cell = p.map.inputCell >= 0 ? p.map.inputCell : p.map.outputCell;
    }
    worker_.watchLine(size_t(device), cell, frequency() * 1000.0);
}

std::vector<Device> Probe::chips() const
{
    std::vector<Device> l;
    for (const DeviceInfo &d : devices_)
        l.push_back({d.idcode, d.irLength, d.bsdl, Mode::Sample, {}});
    return l;
}

Survey::Pin Probe::cellOf(const PinEntry &p)
{
    return {size_t(p.device), p.map.inputCell >= 0 ? p.map.inputCell : p.map.outputCell};
}

QVariantMap Probe::lineReport() { return traffic::line(worker_); }

QVariantList Probe::jtagTrace() { return traffic::commands(worker_.trace(), chips()); }

QVariantList Probe::jtagLive()
{
    std::vector<traffic::Pin> pins;
    for (const PinEntry &p : model_.pins)
        pins.push_back({p.device, cellOf(p).cell, p.name()});
    return traffic::scans(worker_.trace(), chips(), pins);
}

QString Probe::signalName(int i) const
{
    if (i < 0 || i >= pinCount())
        return {};
    const QString found = traffic::name(pin(i).finding), f = pinFunction(i);
    return !found.isEmpty() ? found : f.isEmpty() ? f : tr("möglich: %1").arg(f);
}

void Probe::setSurveying(bool on)
{
    settings_.setValue("surveying", on);
    worker_.setSurveying(on);
    emit surveyingChanged();
}

QStringList Probe::pinNames() const
{
    QStringList l;
    for (const PinEntry &p : model_.pins)
        l << p.name();
    return l;
}

QVariantMap Probe::suggestI2c() const
{
    int scl = -1, sda = -1;
    for (int i = 0; i < pinCount(); ++i) {
        const QString f = pinFunction(i);
        if (scl < 0 && f.startsWith("I2C1_SCL"))
            scl = i;
        if (sda < 0 && f.startsWith("I2C1_SDA"))
            sda = i;
    }
    for (int i = 0; i < pinCount(); ++i) { // better: recognised
        if (pin(i).finding.kind == Survey::Finding::I2cClock)
            scl = i;
        if (pin(i).finding.kind == Survey::Finding::I2cData)
            sda = i;
    }
    return {{"scl", scl}, {"sda", sda}};
}

QUrl Probe::newFile(const QString &name) const
{
    const QString time = QDateTime::currentDateTime().toString("yyyyMMdd-HHmmss");
    return QUrl::fromLocalFile(QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation) + "/properprobe-" + time + "-" + name);
}

void Probe::setPackage(int device, const QString &package)
{
    if (device < 0 || device >= int(devices_.size()))
        return;
    DeviceInfo &d = devices_[size_t(device)];
    const std::string name = package.toStdString();
    if (!d.bsdl || !d.bsdl->packages.count(name) || choosePackage(*d.bsdl, d.package.toStdString()) == name)
        return;
    d.package = package;
    std::map<std::string, std::vector<std::string>> pins;
    for (PinMap &m : buildPinMap(*d.bsdl, name))
        pins[m.port] = std::move(m.pins);
    for (PinEntry &p : model_.pins)
        if (p.device == device)
            p.map.pins = pins[p.map.port];
    model_.touchAll();
    emit devicesChanged();
}

std::vector<PackagePin> Probe::packagePins(int device) const
{
    std::vector<PackagePin> out;
    if (device < 0 || device >= int(devices_.size()) || !devices_[size_t(device)].bsdl)
        return out;
    const DeviceInfo &d = devices_[size_t(device)];
    std::map<std::string, int> entries;
    for (size_t i = 0; i < model_.pins.size(); ++i)
        if (model_.pins[i].device == device)
            entries[model_.pins[i].map.port] = int(i);
    for (const PinMap &m : buildPinMap(*d.bsdl, d.package.toStdString())) {
        const auto it = entries.find(m.port);
        for (const std::string &pin : m.pins)
            out.push_back({QString::fromStdString(pin), QString::fromStdString(m.port), it == entries.end() ? -1 : it->second});
    }
    return out;
}

PackageLayout Probe::layout(int device, const std::vector<PackagePin> &pins) const
{
    if (pins.empty())
        return {};
    std::vector<std::string> numbers;
    for (const PackagePin &p : pins)
        numbers.push_back(p.number.toStdString());
    const DeviceInfo &d = devices_[size_t(device)];
    return layoutPackage(numbers, choosePackage(*d.bsdl, d.package.toStdString()));
}
