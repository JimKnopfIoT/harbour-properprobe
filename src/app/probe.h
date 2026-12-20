// SPDX-FileCopyrightText: 2026 JimKnopfIoT
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once
#include "buslog.h"
#include "package.h"
#include "queries.h"
#include "capture.h"

#include <QAbstractListModel>
#include <QElapsedTimer>
#include <QSettings>
#include <QSortFilterProxyModel>
#include <QTimer>
#include <QTranslator>
#include <QVariant>

struct PinEntry {
    int device = 0;
    properprobe::PinMap map;
    properprobe::PinState state;
    bool known = false;
    int inTrack = -1, outTrack = -1;
    properprobe::Survey::Finding finding; // what its signal looks like
    QString key() const { return QString::number(device) + ":" + name(); }
    QString name() const { return QString::fromStdString(map.port); }
};

struct PackagePin {
    QString number, port;
    int entry = -1; // in the pin model, -1 if the pin cannot be observed
};

class Probe;

class PinModel : public QAbstractListModel {
    Q_OBJECT
public:
    enum Role { NameRole = Qt::UserRole + 1, DetailRole, LevelRole, DrivenRole, WaveRole, ChangesRole, EntryRole, FoundRole };
    explicit PinModel(Probe *p);
    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &i, int role) const override;
    QHash<int, QByteArray> roleNames() const override;
    void reset(std::vector<PinEntry> p);
    void touch(int row) { emit dataChanged(index(row), index(row)); }
    void touchAll();
    std::vector<PinEntry> pins;

private:
    Probe *probe_;
};

class PinFilter : public QSortFilterProxyModel {
    Q_OBJECT
    Q_PROPERTY(QString text MEMBER text_ WRITE setText NOTIFY filterChanged)
    Q_PROPERTY(bool activeOnly MEMBER active_ WRITE setActiveOnly NOTIFY filterChanged)
    Q_PROPERTY(int total READ total NOTIFY totalChanged)
public:
    explicit PinFilter(PinModel *m);
    void setText(const QString &t);
    void setActiveOnly(bool on);
    int total() const { return sourceModel()->rowCount(); }
signals:
    void filterChanged();
    void totalChanged();

protected:
    bool filterAcceptsRow(int row, const QModelIndex &parent) const override;

private:
    QString text_;
    bool active_ = false;
};

// Everything the user interface works with.
class Probe : public QObject {
    Q_OBJECT
    // idle, busy, ready, running, lost (board), unplugged (adapter)
    Q_PROPERTY(QString state READ state NOTIFY stateChanged)
    Q_PROPERTY(bool connected READ connected NOTIFY stateChanged)
    Q_PROPERTY(bool running READ running NOTIFY stateChanged)
    Q_PROPERTY(bool demo READ demo NOTIFY stateChanged)
    Q_PROPERTY(bool present READ present NOTIFY presentChanged) // a J-Link is plugged in
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)
    Q_PROPERTY(QVariantList devices READ devices NOTIFY devicesChanged)
    Q_PROPERTY(double rate READ rate NOTIFY ticked)
    Q_PROPERTY(double seconds READ seconds NOTIFY ticked)
    Q_PROPERTY(int waveCount READ waveCount NOTIFY wavesChanged)
    Q_PROPERTY(QObject *pins READ pins CONSTANT)
    Q_PROPERTY(QObject *queries READ queries CONSTANT)
    Q_PROPERTY(QObject *busLog READ busLog CONSTANT)
    Q_PROPERTY(bool surveying READ surveying WRITE setSurveying NOTIFY surveyingChanged)
    Q_PROPERTY(QString language READ language NOTIFY languageChanged)
    Q_PROPERTY(int frequency READ frequency WRITE setFrequency NOTIFY frequencyChanged) // kHz
public:
    explicit Probe(const QString &translations, QObject *parent = nullptr);
    ~Probe() override { busLog_.cancel(); } // the worker may be waiting in it

    QString state() const { return state_; }
    bool connected() const { return state_ != "idle" && state_ != "busy"; }
    bool running() const { return running_; }
    bool demo() const { return demo_; }
    bool present() const { return present_; }
    QString status() const { return status_; }
    QVariantList devices() const;
    double rate() const { return rate_; }
    double seconds() const { return capture_.empty() ? 0 : capture_.end() - capture_.begin(); }
    int waveCount() const { return int(waves_.size()); }
    QObject *pins() { return &filter_; }
    QObject *queries() { return &queries_; }
    QObject *busLog() { return &busLog_; }
    bool surveying() const { return settings_.value("surveying", true).toBool(); }
    void setSurveying(bool on);
    QString language() const { return language_; }
    int frequency() const { return settings_.value("frequency", 4000).toInt(); }
    void setFrequency(int kHz);

    const properprobe::Capture &capture() const { return capture_; }
    const std::vector<int> &waves() const { return waves_; }
    const PinEntry &pin(int i) const { return model_.pins.at(size_t(i)); }
    int pinCount() const { return int(model_.pins.size()); }
    bool hasWave(int pin) const;
    int track(int pin) const; // the level at the pin, or of the driver if it has no input cell
    properprobe::Level level(int pin) const;
    bool driven(int pin) const; // by the chip
    uint64_t changes(int pin) const;
    std::vector<PackagePin> packagePins(int device) const;
    properprobe::PackageLayout layout(int device, const std::vector<PackagePin> &pins) const;

    Q_INVOKABLE void connectJlink();
    Q_INVOKABLE void openDemo();
    Q_INVOKABLE void disconnectAll();
    Q_INVOKABLE void start();
    Q_INVOKABLE void stop();
    Q_INVOKABLE void clear();
    Q_INVOKABLE void toggleWave(int pin);
    Q_INVOKABLE void clearWaves();
    Q_INVOKABLE QVariantList bsdlFiles() const;
    Q_INVOKABLE void assignBsdl(int device, const QString &file);
    // Newest first; every entry has time, kind, text, bits, tdi, tdo, count and rate.
    Q_INVOKABLE QVariantList jtagTrace();
    // The same for the latest scans one by one, with the pins that changed.
    Q_INVOKABLE QVariantList jtagLive();
    // Watches a single pin as fast as possible, -1 ends it.
    Q_INVOKABLE void watchLine(int pin);
    Q_INVOKABLE QVariantMap lineReport();
    Q_INVOKABLE QString pinName(int pin) const { return pin >= 0 && pin < pinCount() ? this->pin(pin).name() : QString(); }
    Q_INVOKABLE QString pinFunction(int pin) const; // e.g. USART1_TX, empty if unknown
    Q_INVOKABLE QString signalName(int pin) const; // recognised, or possible by its function
    Q_INVOKABLE QStringList pinNames() const;
    Q_INVOKABLE QVariantMap suggestI2c() const; // pins scl and sda, -1: unknown
    Q_INVOKABLE QUrl newFile(const QString &name) const; // in the documents folder
    Q_INVOKABLE int findPin(const QString &name) const;
    Q_INVOKABLE void clearTrace() { worker_.trace().clear(); }
    Q_INVOKABLE void setPackage(int device, const QString &package);
    Q_INVOKABLE void chooseLanguage(const QString &code); // de, en or empty for the system
    Q_INVOKABLE QString savedLanguage() const { return settings_.value("language").toString(); }
    void useLanguage(const QString &code);

signals:
    void stateChanged();
    void presentChanged();
    void statusChanged();
    void devicesChanged();
    void pinsReset();
    void wavesChanged();
    void ticked();
    void cleared();
    void languageChanged();
    void frequencyChanged();
    void surveyingChanged();

private:
    struct DeviceInfo {
        std::optional<uint32_t> idcode;
        int irLength = 0;
        std::shared_ptr<const properprobe::Bsdl> bsdl;
        QString file, package;
    };
    struct Result {
        std::vector<DeviceInfo> devices;
        QString error, note;
    };
    using Opener = std::function<std::unique_ptr<properprobe::Transport>()>;
    Opener jlinkOpener() const;
    void connectChain(Opener open, bool demo);
    void connected(const Result &r);
    void reconnect();
    void rebuildPins();
    void setState(const QString &s);
    void setStatus(const QString &s);
    void tick();
    void look();
    std::vector<properprobe::Device> chips() const;
    static properprobe::Survey::Pin cellOf(const PinEntry &p);

    QSettings settings_;
    QString translations_, language_;
    QTranslator translator_;
    QString state_ = "idle", status_;
    bool demo_ = false, running_ = false, present_ = false, reconnecting_ = false;
    int generation_ = 0; // of the connection; answers for an older one are dropped
    std::vector<DeviceInfo> devices_;
    properprobe::Capture capture_;
    PinModel model_;
    PinFilter filter_;
    std::vector<int> waves_;
    QTimer timer_, lookTimer_, reconnectTimer_;
    QElapsedTimer rateTimer_;
    long rateSamples_ = 0;
    double rate_ = 0;
    BusLog busLog_{worker_, [this](int i) {
        return i >= 0 && i < pinCount() ? cellOf(pin(i)) : properprobe::Survey::Pin{0, -1};
    }};
    Queries queries_{worker_, [this] { return chips(); }};
    Worker worker_; // last member: its thread ends before the rest goes away
};
