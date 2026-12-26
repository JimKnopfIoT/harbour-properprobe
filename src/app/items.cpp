// SPDX-FileCopyrightText: 2026 JimKnopfIoT
// SPDX-License-Identifier: GPL-3.0-or-later

#include "items.h"

#include <QFontMetricsF>
#include <QGuiApplication>
#include <QPainter>
#include <QPainterPath>

#include <algorithm>
#include <cmath>

using namespace properprobe;

static const QColor Green("#28c76f"), Orange("#ff8a00"), Blue("#4db8ff"), Grey("#6b6f7a"), Red("#ff4d4d"), Violet("#b58cff"),
    Dim("#9a9ca5");

static QColor faded(QColor c, int alpha)
{
    c.setAlpha(alpha);
    return c;
}

static void setFontSize(QPainter *p, double pixels)
{
    QFont f = p->font();
    f.setPixelSize(std::max(1, int(pixels)));
    p->setFont(f);
}

WaveItem::WaveItem(QQuickItem *parent) : QQuickPaintedItem(parent)
{
    setAntialiasing(true);
    connect(this, &WaveItem::viewChanged, this, [this] { update(); });
}

static int trackOf(const PinEntry &p) { return p.inTrack >= 0 ? p.inTrack : p.outTrack; }

static Level levelOf(const Session *s, int pin) { return s->level(pin, s->pin(pin).inTrack < 0); }

static bool driven(const Session *s, int pin) // by the chip, or by the app in EXTEST
{
    if (s->pin(pin).outTrack < 0)
        return false;
    const Level l = s->level(pin, true);
    return isHigh(l) || isLow(l);
}

void WaveItem::setProbe(QObject *o)
{
    Session *p = qobject_cast<Session *>(o);
    if (!p || p == probe_)
        return;
    probe_ = p;
    connect(p, &Session::ticked, this, &WaveItem::onTick);
    connect(p, &Session::triggerDone, this, &WaveItem::showRange);
    connect(p, &Session::triggerChanged, this, [this] { update(); });
    const auto changed = [this] {
        chosen_ = -1;
        limitScroll();
        emit viewChanged();
    };
    connect(p->waves(), &WaveModel::countChanged, this, changed);
    connect(p->waves(), &QAbstractItemModel::modelReset, this, changed);
    connect(p->waves(), &QAbstractItemModel::rowsMoved, this, changed);
    connect(p->waves(), &QAbstractItemModel::dataChanged, this, [this] { update(); });
    connect(p, &Session::recordingCleared, this, [this] {
        start_ = 0;
        follow_ = true;
        clearCursors();
    });
    if (p->valueTime() >= 0) { // set on another page
        a_ = p->valueTime();
        follow_ = false;
        start_ = a_ - span_ / 2;
    }
    emit viewChanged();
    onTick();
}

void WaveItem::onTick()
{
    if (!isVisible())
        return;
    if (follow_)
        start_ = std::max(std::max(0.0, probe_->capture().begin()), probe_->capture().end() - span_ * .97);
    update();
}

void WaveItem::setFollow(bool on)
{
    follow_ = on;
    emit viewChanged();
    if (on && probe_)
        onTick();
}

void WaveItem::zoom(double factor, double x)
{
    if (width() <= 0)
        return;
    const double t = toTime(x);
    span_ = std::max(50e-6, std::min(36000.0, span_ * factor));
    if (!follow_)
        start_ = t - x / width() * span_;
    emit viewChanged();
    if (follow_ && probe_)
        onTick();
}

std::vector<WaveItem::Line> WaveItem::lines() const
{
    std::vector<Line> l;
    if (!probe_)
        return l;
    if (pin_ >= 0) {
        if (pin_ < probe_->pins()->sourceModel()->rowCount())
            l.push_back({-1, pin_});
        return l;
    }
    const auto &rows = probe_->waves()->rows;
    for (int r = 0; r < int(rows.size()); ++r) {
        const WaveRow &w = rows[size_t(r)];
        const bool twice = !w.isBus() && w.output
            && std::any_of(rows.begin(), rows.end(), [&](const WaveRow &o) { return o.pin == w.pin && !o.output && !o.isBus(); });
        if (!twice)
            l.push_back({r, w.isBus() ? -1 : w.pin});
    }
    return l;
}

std::vector<int> WaveItem::tracks(const Line &l) const
{
    return l.pin >= 0 ? std::vector<int>{trackOf(probe_->pin(l.pin))} : probe_->waves()->tracks(l.row);
}

QVariantMap WaveItem::rowInfo(int row) const
{
    QVariantMap m;
    if (!probe_ || row < 0 || row >= probe_->waves()->count())
        return m;
    const auto names = probe_->waves()->roleNames();
    for (auto it = names.begin(); it != names.end(); ++it)
        m[QString::fromLatin1(it.value())] = probe_->waves()->data(probe_->waves()->index(row), it.key());
    if (const int pin = m["pin"].toInt(); pin >= 0) // both directions are one line
        m["drivable"] = probe_->pins()->sourceModel()->index(pin, 0).data(PinModel::DrivableRole);
    m["row"] = row;
    return m;
}

void WaveItem::limitScroll()
{
    const double all = double(lines().size()) * row_;
    scroll_ = std::max(0.0, std::min(scroll_, all - (height() - axis())));
}

void WaveItem::pan(double dx, double dy)
{
    if (width() <= 0)
        return;
    if (dx != 0) {
        follow_ = false;
        start_ -= dx / width() * span_;
    }
    scroll_ -= dy;
    limitScroll();
    emit viewChanged();
}

void WaveItem::setSpan(double s)
{
    if (!(s > 0))
        return;
    s = std::max(50e-6, std::min(36000.0, s));
    const double at = a_ >= start_ && a_ <= start_ + span_ ? a_ : start_ + span_ / 2;
    if (!follow_)
        start_ = at - (at - start_) / span_ * s;
    span_ = s;
    emit viewChanged();
    if (follow_ && probe_)
        onTick();
}

void WaveItem::fit()
{
    if (probe_ && !probe_->capture().empty())
        showRange(probe_->beginTime(), probe_->endTime());
}

void WaveItem::showRange(double from, double to)
{
    const double len = std::max(to - from, 1e-3);
    follow_ = false;
    span_ = len * 1.04;
    start_ = from - len * .02;
    emit viewChanged();
}

int WaveItem::nameAt(double x, double y) const
{
    const std::vector<Line> l = lines();
    const double inside = y - axis() + scroll_;
    const int n = int(inside / row_);
    if (y < axis() || n >= int(l.size()) || inside - n * row_ > font_ * 1.7 || x > width() * .7)
        return -1;
    return l[size_t(n)].row;
}

void WaveItem::placeCursor(double x, double y, bool second)
{
    if (!probe_ || width() <= 0)
        return;
    double t = toTime(x);
    const std::vector<Line> l = lines();
    const int n = int((y - axis() + scroll_) / row_);
    if (!second)
        chosen_ = -1;
    if (y > axis() && n < int(l.size())) {
        if (!second)
            chosen_ = l[size_t(n)].row;
        const double tapped = t;
        double best = font_ * 1.5;
        for (int track : tracks(l[size_t(n)])) {
            const auto &c = probe_->capture().tracks()[size_t(track)].changes;
            const long i = probe_->capture().find(track, tapped);
            for (long k : {i, i + 1})
                if (k >= 0 && k < long(c.size())) {
                    const double d = std::abs(toX(c[size_t(k)].time) - x);
                    if (d < best) {
                        best = d;
                        t = c[size_t(k)].time;
                    }
                }
        }
    }
    (second ? b_ : a_) = std::max(t, 0.0);
    if (!second)
        probe_->setValueTime(a_);
    emit viewChanged();
}

void WaveItem::clearCursors()
{
    a_ = b_ = -1;
    chosen_ = -1;
    if (probe_)
        probe_->setValueTime(-1);
    emit viewChanged();
}

bool WaveItem::jumpEdge(bool forward)
{
    if (!probe_)
        return false;
    std::vector<int> all;
    for (const Line &l : lines())
        if (chosen_ < 0 || l.row == chosen_)
            for (int t : tracks(l))
                all.push_back(t);
    const double from = a_ >= 0 ? a_ : start_ + span_ / 2, eps = 1e-9;
    double best = forward ? 1e300 : -1e300;
    const Capture &cap = probe_->capture();
    // Only real edges: no change from or to a gap.
    const auto edge = [](const std::vector<Change> &c, long k) {
        return k > 0 && c[size_t(k)].level != Level::Gap && c[size_t(k - 1)].level != Level::Gap;
    };
    for (int t : all) {
        const auto &c = cap.tracks()[size_t(t)].changes;
        long k = cap.find(t, from);
        if (forward) {
            for (++k; k < long(c.size()); ++k)
                if (c[size_t(k)].time > from + eps && edge(c, k)) {
                    best = std::min(best, c[size_t(k)].time);
                    break;
                }
        } else {
            for (; k >= 0; --k)
                if (c[size_t(k)].time < from - eps && edge(c, k)) {
                    best = std::max(best, c[size_t(k)].time);
                    break;
                }
        }
    }
    if (std::abs(best) > 1e299)
        return false;
    a_ = best;
    probe_->setValueTime(best);
    follow_ = false;
    if (best < start_ || best > start_ + span_)
        start_ = best - span_ / 2;
    emit viewChanged();
    return true;
}

void WaveItem::goTo(double t)
{
    if (!probe_ || t < 0)
        return;
    follow_ = false;
    start_ = t - span_ / 2;
    a_ = t;
    probe_->setValueTime(t);
    emit viewChanged();
}

// Green while something outside sets the level, orange while the chip drives it.
void WaveItem::paintTrace(QPainter *p, int pin, double hi, double lo)
{
    const Capture &cap = probe_->capture();
    const PinEntry &e = probe_->pin(pin);
    const int track = trackOf(e);
    const auto &c = cap.tracks()[size_t(track)].changes;
    if (c.empty())
        return;
    const double mid = (hi + lo) / 2, right = std::min(width(), toX(cap.end()));
    const double line = std::max(1.5, font_ / 10);
    const auto colour = [&](double t) {
        if (e.outTrack < 0)
            return Green;
        const Level o = cap.at(e.outTrack, t);
        return isHigh(o) || isLow(o) ? Orange : Green;
    };
    double lastY = -1;
    for (size_t i = size_t(std::max(0L, cap.find(track, start_))); i < c.size(); ++i) {
        const double x0 = std::max(0.0, toX(c[i].time));
        if (x0 > right)
            break;
        // Several changes within one pixel become a solid bar.
        size_t k = i;
        while (k + 1 < c.size() && toX(c[k + 1].time) < x0 + 1)
            ++k;
        const QColor now = colour(std::max(start_, c[k].time));
        if (k > i + 1) {
            p->fillRect(QRectF(x0, hi, 1, lo - hi), faded(now, 110));
            lastY = -1;
        }
        i = k;
        const double x1 = i + 1 < c.size() ? std::min(right, toX(c[i + 1].time)) : right;
        if (x1 <= x0)
            continue;
        const Level l = c[i].level;
        if (l == Level::Gap) {
            p->fillRect(QRectF(x0, hi, x1 - x0, lo - hi), faded(Red, 45));
            lastY = -1;
            continue;
        }
        const double y = isHigh(l) ? hi : isLow(l) ? lo : mid;
        if (isHigh(l))
            p->fillRect(QRectF(x0, hi, x1 - x0, lo - hi), faded(now, 30));
        p->setPen(QPen(isHigh(l) || isLow(l) ? now : Grey, line));
        if (lastY >= 0 && lastY != y)
            p->drawLine(QPointF(x0, lastY), QPointF(x0, y));
        p->drawLine(QPointF(x0, y), QPointF(x1, y));
        lastY = y;
    }
}

void WaveItem::paintBus(QPainter *p, const Line &l, double hi, double lo)
{
    const Capture &cap = probe_->capture();
    if (cap.empty())
        return;
    const std::vector<int> all = tracks(l);
    const QColor color = probe_->waves()->rows[size_t(l.row)].output ? Orange : Green;
    const double mid = (hi + lo) / 2, right = std::min(width(), toX(cap.end())), slope = font_ * .3;
    double t = std::max(start_, cap.begin());
    while (toX(t) < right) {
        const BusValue v = busAt(cap, all, t);
        double next = nextChange(cap, all, t);
        while (toX(next) < right && busAt(cap, all, next) == v) // for example High to Pull1
            next = nextChange(cap, all, next);
        const double x0 = toX(t), x1 = std::min(right, toX(next));
        if (x1 < x0 + 1 && x1 < right) { // too many changes for this zoom level
            p->fillRect(QRectF(x0, hi, 1, lo - hi), faded(color, 110));
            t = std::max(next, toTime(x0 + 1));
            continue;
        }
        t = next;
        if (v.unknown) {
            p->fillRect(QRectF(x0, hi, x1 - x0, lo - hi), faded(Red, 45));
            continue;
        }
        p->setPen(QPen(v.allFloating() ? Grey : color, std::max(1.5, font_ / 10)));
        if (v.allFloating()) {
            p->drawLine(QPointF(x0, mid), QPointF(x1, mid));
            continue;
        }
        const double s = std::min(slope, (x1 - x0) / 2);
        p->setBrush(faded(color, 30));
        p->drawPolygon(QPolygonF({{x0, mid}, {x0 + s, hi}, {x1 - s, hi}, {x1, mid}, {x1 - s, lo}, {x0 + s, lo}}));
        p->setBrush(Qt::NoBrush);
        const QString text = QString::fromStdString(toString(v));
        if (p->fontMetrics().width(text) + font_ * .8 < x1 - x0) {
            p->setPen(Qt::white);
            p->drawText(QRectF(x0, hi, x1 - x0, lo - hi), Qt::AlignCenter, text);
        }
    }
}

void WaveItem::paint(QPainter *p)
{
    if (!probe_ || width() <= 0)
        return;
    const double w = width(), h = height(), top0 = axis();
    setFontSize(p, font_);

    // Grid with 1-2-5 steps
    const double raw = span_ * font_ * 6 / w, mag = std::pow(10, std::floor(std::log10(raw)));
    const double step = mag * (raw / mag <= 1 ? 1 : raw / mag <= 2 ? 2 : raw / mag <= 5 ? 5 : 10);
    const int digits = std::max(0, std::min(7, int(std::ceil(-std::log10(step) - 1e-9))));
    for (double n = std::max(0.0, std::ceil(start_ / step)); n * step < start_ + span_; ++n) {
        const double x = toX(n * step);
        p->setPen(QColor(255, 255, 255, 20));
        p->drawLine(QPointF(x, top0), QPointF(x, h));
        p->setPen(Dim);
        p->drawText(QRectF(x - font_ * 5, 0, font_ * 10, top0), Qt::AlignCenter, QString::number(n * step, 'f', digits) + " s");
    }

    p->save();
    p->setClipRect(QRectF(0, top0, w, h - top0));
    const std::vector<Line> all = lines();
    const WaveModel *waves = probe_->waves();
    for (int n = std::max(0, int(scroll_ / row_)); n < int(all.size()); ++n) {
        const double top = top0 + n * row_ - scroll_;
        if (top > h)
            break;
        const Line &line = all[size_t(n)];
        if (line.row >= 0 && line.row == chosen_)
            p->fillRect(QRectF(0, top, w, row_), faded(Green, 20));
        p->setPen(QColor(255, 255, 255, 16));
        p->drawLine(QPointF(0, top + row_ - .5), QPointF(w, top + row_ - .5));
        const double hi = top + font_ * 1.6, lo = top + row_ - font_ * .5;
        QString name, more, value, condition;
        QColor moreColor = Blue, valueColor = Green;
        if (line.pin >= 0) {
            paintTrace(p, line.pin, hi, lo);
            const Level l = levelOf(probe_, line.pin);
            name = probe_->pin(line.pin).label();
            const Session::PinUseText use = probe_->pinUse(line.pin);
            more = use.source == Session::PinUseText::Possible ? tr("möglich: %1").arg(use.text) : use.text;
            moreColor = use.source == Session::PinUseText::Possible || !use.used ? Dim : Violet;
            value = l == Level::Gap ? "?" : isHigh(l) ? "1" : isLow(l) ? "0" : "Z";
            valueColor = l == Level::Gap ? Red : driven(probe_, line.pin) ? Orange : Green;
        } else {
            paintBus(p, line, hi, lo);
            const WaveRow &b = waves->rows[size_t(line.row)];
            name = b.name;
            more = QString("%1 Bit").arg(b.pins.size());
            moreColor = Dim;
            value = waves->data(waves->index(line.row), WaveModel::ValueRole).toString();
            valueColor = b.output ? Orange : Green;
        }
        if (line.row >= 0) {
            const QString match = waves->data(waves->index(line.row), WaveModel::MatchRole).toString();
            const int kind = waves->data(waves->index(line.row), WaveModel::TriggerRole).toInt();
            static const char *const signs[]{"", "↑", "↓", "↕", "=1", "=0"};
            condition = !match.isEmpty() ? "=" + match : QString::fromUtf8(signs[kind]);
        }
        const QRectF label(font_ * .4, top + font_ * .15, w - font_ * .8, font_ * 1.35);
        const auto left = Qt::AlignLeft | Qt::AlignVCenter;
        double at = 0;
        const auto put = [&](const QString &text, const QColor &c) {
            p->setPen(c);
            p->drawText(label.adjusted(at, 0, 0, 0), left, text);
            at += p->fontMetrics().width(text + "  ");
        };
        put(name + (line.row >= 0 ? " ›" : ""), Qt::white);
        if (!condition.isEmpty())
            put("T" + condition, Red);
        if (!more.isEmpty())
            put(p->fontMetrics().elidedText(more, Qt::ElideRight, std::max(0, int(label.width() - at - p->fontMetrics().width(value + "  ")))), moreColor);
        p->setPen(valueColor);
        p->drawText(label, Qt::AlignRight | Qt::AlignVCenter, value);
    }
    p->restore();

    const auto cursor = [&](double t, const QColor &c, const QString &name) {
        const double x = toX(t);
        if (t < 0 || x < 0 || x > w)
            return;
        p->setPen(QPen(c, std::max(1.5, font_ / 12)));
        p->drawLine(QPointF(x, top0), QPointF(x, h));
        const QRectF box(std::max(0.0, std::min(w - font_ * 1.6, x - font_ * .8)), font_ * .2, font_ * 1.6, font_ * 1.6);
        p->setPen(Qt::NoPen);
        p->setBrush(c);
        p->drawEllipse(box);
        p->setPen(QColor("#0d0e12"));
        p->drawText(box, Qt::AlignCenter, name);
        p->setBrush(Qt::NoBrush);
    };
    if (pin_ < 0)
        cursor(probe_->triggerTime(), Red, "T");
    cursor(b_, Violet, "B");
    cursor(a_, Blue, "A");
}

PackageItem::PackageItem(QQuickItem *parent) : QQuickPaintedItem(parent)
{
    setAntialiasing(true);
    connect(this, &PackageItem::changed, this, [this] {
        measure();
        arrange();
    });
}

void PackageItem::setProbe(QObject *o)
{
    Session *p = qobject_cast<Session *>(o);
    if (!p || p == probe_)
        return;
    probe_ = p;
    const auto refresh = [this] {
        update();
        if (selected_ >= 0)
            emit selectedChanged();
    };
    connect(p, &Session::devicesChanged, this, &PackageItem::rebuild);
    connect(p, &Session::ticked, this, [this, refresh] {
        if (isVisible() && ++ticks_ % 3 == 0)
            refresh();
    });
    connect(p, &Session::valueTimeChanged, this, refresh);
    connect(p->roles(), &PinRoles::changed, this, [this, refresh] {
        if (measure())
            arrange();
        refresh();
    });
    connect(p->pins()->sourceModel(), &QAbstractItemModel::dataChanged, this, [this, refresh] {
        if (!probe_->running()) // otherwise ticked() is enough
            refresh();
    });
    connect(p->waves(), &WaveModel::countChanged, this, refresh);
    connect(p->waves(), &QAbstractItemModel::modelReset, this, refresh);
    rebuild();
}

void PackageItem::setDevice(int d)
{
    if (d == device_)
        return;
    device_ = d;
    rebuild();
}

void PackageItem::rebuild()
{
    const QString before = selected_ >= 0 ? pins_[size_t(selected_)].number : QString();
    selected_ = -1;
    if (probe_) {
        pins_ = probe_->packagePins(device_);
        std::vector<std::string> numbers;
        for (const PackagePin &p : pins_)
            numbers.push_back(p.number.toStdString());
        const QVariantMap d = probe_->devices().value(device_).toMap();
        layout_ = layoutPackage(numbers, d["package"].toString().toStdString(), PackageShape(d["shape"].toInt()));
        for (size_t i = 0; i < pins_.size() && !before.isEmpty(); ++i)
            if (pins_[i].number == before)
                selected_ = int(i);
    }
    std::fill(std::begin(room_), std::end(room_), 0.0);
    emit changed();
    emit selectedChanged();
}

// Only ever grows for a chip, so that it does not jump about.
bool PackageItem::measure()
{
    if (!probe_ || layout_.places.size() != pins_.size())
        return false;
    QFont f = QGuiApplication::font();
    f.setPixelSize(std::max(1, int(font_)));
    const QFontMetricsF metrics(f);
    bool grown = false;
    for (size_t i = 0; i < pins_.size(); ++i) {
        const PackagePlace::Side side = layout_.places[i].side;
        const int k = side == PackagePlace::Left ? 0 : side == PackagePlace::Right ? 1 : side == PackagePlace::Top ? 2 : side == PackagePlace::Bottom ? 3 : -1;
        if (k < 0)
            continue;
        QString text = pins_[i].port;
        if (pins_[i].entry >= 0) {
            text = probe_->pin(pins_[i].entry).label();
            if (const QString use = probe_->pinUse(pins_[i].entry).text; !use.isEmpty())
                text += " " + use + "?";
        }
        const double need = metrics.width(text) + font_ * 1.8; // with the pin and gaps
        if (need > room_[k]) {
            room_[k] = need;
            grown = true;
        }
    }
    return grown;
}

void PackageItem::geometryChanged(const QRectF &now, const QRectF &before)
{
    QQuickPaintedItem::geometryChanged(now, before);
    arrange();
    limitPan();
}

void PackageItem::arrange()
{
    rects_.assign(pins_.size(), QRectF());
    body_ = QRectF();
    update();
    const double w = width(), h = height();
    const int n = layout_.perSide;
    if (n <= 0 || w <= 0 || h <= 0 || layout_.places.size() != pins_.size())
        return;
    const double lead = font_ * .8;
    if (layout_.shape == PackageShape::Grid) {
        const int rows = int(layout_.rows.size());
        pitch_ = std::min((w - font_ * 4) / n, (h - font_ * 4) / rows);
        body_ = QRectF((w - n * pitch_) / 2, (h - rows * pitch_) / 2, n * pitch_, rows * pitch_);
    } else {
        // Room for the signal names outside
        const bool dual = layout_.shape == PackageShape::Dual;
        // As large as the texts allow, but not so small that they touch each other
        const double least = std::max(font_ * 8, font_ * n / .9), most = std::max(least, std::min(w, h) - font_ * 14);
        const double tall = dual ? h - font_ * 2 : std::max(least, std::min({most, w - room_[0] - room_[1], h - room_[2] - room_[3]}));
        const double wide = dual ? std::min(tall, w * .4) : tall;
        pitch_ = tall * .9 / n;
        // In the middle, moved only as far as one side needs it
        const auto place = [](double all, double body, double before, double after) {
            const double free = all - body;
            return free < before + after ? free * before / (before + after) : std::max(before, std::min(free / 2, free - after));
        };
        body_ = QRectF(place(w, wide, room_[0], room_[1]), dual ? (h - tall) / 2 : place(h, tall, room_[2], room_[3]), wide, tall);
    }
    const double thick = pitch_ * .62;
    const auto offset = [&](int at) { return body_.height() * .05 + at * pitch_ + pitch_ * .19; };
    for (size_t i = 0; i < pins_.size(); ++i) {
        const PackagePlace &p = layout_.places[i];
        QRectF &r = rects_[i];
        switch (p.side) {
        case PackagePlace::Ball:
            r = QRectF(0, 0, pitch_ * .72, pitch_ * .72);
            r.moveCenter({body_.left() + (p.at + .5) * pitch_, body_.top() + (p.row + .5) * pitch_});
            break;
        case PackagePlace::Left: r = QRectF(body_.left() - lead, body_.top() + offset(p.at), lead, thick); break;
        case PackagePlace::Right: r = QRectF(body_.right(), body_.top() + offset(p.at), lead, thick); break;
        case PackagePlace::Top: r = QRectF(body_.left() + offset(p.at), body_.top() - lead, thick, lead); break;
        case PackagePlace::Bottom: r = QRectF(body_.left() + offset(p.at), body_.bottom(), thick, lead); break;
        case PackagePlace::Center:
            r = QRectF(0, 0, body_.width() * .35, body_.width() * .35);
            r.moveCenter(body_.center());
            break;
        case PackagePlace::Nowhere: break;
        }
    }
}

void PackageItem::limitPan()
{
    const double mx = width() * (zoom_ - 1), my = height() * (zoom_ - 1);
    offset_.setX(std::min(0.0, std::max(-mx, offset_.x())));
    offset_.setY(std::min(0.0, std::max(-my, offset_.y())));
    update();
}

void PackageItem::zoom(double factor, double x, double y)
{
    const double z = std::max(1.0, std::min(8.0, zoom_ * factor));
    const QPointF at(x, y);
    offset_ = at - (at - offset_) * (z / zoom_);
    zoom_ = z;
    limitPan();
}

void PackageItem::pan(double dx, double dy)
{
    offset_ += QPointF(dx, dy);
    limitPan();
}

void PackageItem::fit()
{
    zoom_ = 1;
    limitPan();
}

// Takes the nearest pin, fingers are wide.
void PackageItem::tap(double x, double y)
{
    const QPointF at = (QPointF(x, y) - offset_) / zoom_;
    double best = std::max(pitch_, font_ * 1.5 / zoom_);
    int hit = -1;
    for (size_t i = 0; i < rects_.size(); ++i) {
        if (rects_[i].isEmpty())
            continue;
        // Names outside belong to the pin as well.
        QRectF r = rects_[i];
        switch (layout_.places[i].side) {
        case PackagePlace::Left: r.setLeft(r.left() - font_ * 6); break;
        case PackagePlace::Right: r.setRight(r.right() + font_ * 6); break;
        case PackagePlace::Top: r.setTop(r.top() - font_ * 6); break;
        case PackagePlace::Bottom: r.setBottom(r.bottom() + font_ * 6); break;
        default: break;
        }
        const double dx = std::max(0.0, std::max(r.left() - at.x(), at.x() - r.right()));
        const double dy = std::max(0.0, std::max(r.top() - at.y(), at.y() - r.bottom()));
        const double d = std::sqrt(dx * dx + dy * dy);
        if (d < best) {
            best = d;
            hit = int(i);
        }
    }
    selected_ = hit;
    update();
    emit selectedChanged();
}

void PackageItem::select(const QString &number)
{
    for (size_t i = 0; i < pins_.size(); ++i)
        if (pins_[i].number == number)
            selected_ = int(i);
    update();
    emit selectedChanged();
}

QVariantMap PackageItem::selected() const
{
    if (selected_ < 0 || selected_ >= int(pins_.size()))
        return {};
    const PackagePin &p = pins_[size_t(selected_)];
    QVariantMap m{{"number", p.number}, {"name", p.port}, {"entry", p.entry}};
    if (p.entry >= 0) {
        const PinEntry &e = probe_->pin(p.entry);
        const auto level = [&](bool output) {
            const Level l = probe_->level(p.entry, output);
            return (output ? e.outTrack : e.inTrack) < 0 ? QString("–") : l == Level::Gap ? QString("?") : QString::fromUtf8(toString(l));
        };
        const QModelIndex i = probe_->pins()->sourceModel()->index(p.entry, 0);
        m["name"] = e.label() + (e.alias.isEmpty() ? QString() : " (" + p.port + ")");
        m["input"] = level(false);
        m["output"] = level(true);
        m["changes"] = i.data(PinModel::CountRole);
        m["drivable"] = i.data(PinModel::DrivableRole);
        m["wave"] = probe_->waves()->hasPin(p.entry);
        const Session::PinUseText use = probe_->pinUse(p.entry);
        const QString detail = probe_->pinUseDetail(p.entry);
        m["use"] = !detail.isEmpty() ? detail : use.source == Session::PinUseText::Possible ? tr("möglich: %1").arg(use.text) : use.text;
    }
    return m;
}

void PackageItem::paint(QPainter *p)
{
    if (!probe_ || body_.isEmpty())
        return;
    const bool grid = layout_.shape == PackageShape::Grid;
    p->translate(offset_);
    p->scale(zoom_, zoom_);
    const double line = std::max(1.2, font_ / 16);

    p->setPen(QPen(faded(Green, 110), line));
    p->setBrush(QColor(255, 255, 255, 10));
    p->drawRoundedRect(grid ? body_.adjusted(-4, -4, 4, 4) : body_, font_ * .5, font_ * .5);
    if (grid) {
        setFontSize(p, std::min(font_, pitch_ * .6));
        p->setPen(Dim);
        for (int c = 0; c < layout_.perSide; ++c)
            p->drawText(QRectF(body_.left() + c * pitch_, body_.top() - font_ * 1.8, pitch_, font_ * 1.5), Qt::AlignCenter,
                        QString::number(c + 1));
        for (size_t r = 0; r < layout_.rows.size(); ++r)
            p->drawText(QRectF(body_.left() - font_ * 2.2, body_.top() + double(r) * pitch_, font_ * 1.8, pitch_),
                        Qt::AlignRight | Qt::AlignVCenter, QString::fromStdString(layout_.rows[r]));
    }

    for (size_t i = 0; i < pins_.size() && i < rects_.size(); ++i) {
        const QRectF &r = rects_[i];
        if (r.isEmpty())
            continue;
        const PackagePin &pin = pins_[i];
        const PackagePlace::Side side = layout_.places[i].side;
        QColor edge = faded(Grey, 130), fill = faded(Grey, 35);
        if (pin.entry >= 0) {
            const Level l = levelOf(probe_, pin.entry);
            edge = l == Level::Gap ? Red : isHigh(l) || isLow(l) ? (driven(probe_, pin.entry) ? Orange : Green) : Blue;
            fill = faded(edge, isHigh(l) ? 230 : 25);
        }
        const auto shape = [&](const QRectF &q) {
            if (side == PackagePlace::Ball)
                p->drawEllipse(q);
            else
                p->drawRoundedRect(q, 2, 2);
        };
        p->setPen(QPen(edge, line));
        p->setBrush(fill);
        shape(r);
        const bool chosen = int(i) == selected_;
        if (chosen || (pin.entry >= 0 && probe_->waves()->hasPin(pin.entry))) {
            p->setPen(QPen(chosen ? QColor(Qt::white) : Violet, line * 1.5));
            p->setBrush(Qt::NoBrush);
            shape(r.adjusted(-line * 2, -line * 2, line * 2, line * 2));
        }

        const QColor text = chosen ? Blue : pin.entry >= 0 ? QColor(Qt::white) : Grey;
        if (side == PackagePlace::Ball || side == PackagePlace::Center) {
            setFontSize(p, std::min(font_, side == PackagePlace::Ball ? pitch_ * .2 : font_));
            p->setPen(side == PackagePlace::Ball && fill.alpha() > 200 ? QColor("#0d0e12") : text);
            p->drawText(r, Qt::AlignCenter, p->fontMetrics().elidedText(pin.entry >= 0 ? probe_->pin(pin.entry).label() : pin.port, Qt::ElideRight, int(r.width())));
            continue;
        }
        // Number inside, name outside; turned by 90 degrees at the top and bottom
        const bool upright = side == PackagePlace::Top || side == PackagePlace::Bottom;
        const bool before = side == PackagePlace::Left || side == PackagePlace::Bottom; // the name ends at the pin
        p->save();
        p->translate(r.center());
        if (upright)
            p->rotate(-90);
        const double gap = font_ * .4 + font_ * .3;
        const double space = side == PackagePlace::Left ? body_.left() : side == PackagePlace::Right ? width() - body_.right()
            : side == PackagePlace::Top ? body_.top() : height() - body_.bottom();
        const double len = std::max(font_, space - font_ * .4 - gap); // to the edge of the item
        const QRectF low(-gap - len, -font_, len, font_ * 2), up(gap, -font_, len, font_ * 2);
        setFontSize(p, std::min(font_, pitch_));
        p->setPen(text);
        const QString name = p->fontMetrics().elidedText(pin.entry >= 0 ? probe_->pin(pin.entry).label() : pin.port, Qt::ElideRight, int(len));
        const auto towards = Qt::AlignVCenter | (before ? Qt::AlignRight : Qt::AlignLeft);
        p->drawText(before ? low : up, towards, name);
        // Behind it what it is used for, as far as there is room
        if (pin.entry >= 0) {
            const Session::PinUseText use = probe_->pinUse(pin.entry);
            const double at = gap + p->fontMetrics().width(name + " ");
            const double left = len + gap - at;
            const bool possible = use.source == Session::PinUseText::Possible;
            if (!use.text.isEmpty() && left > font_ * 1.5) {
                p->setPen(possible || !use.used ? Grey : Violet);
                p->drawText(QRectF(before ? -at - left : at, -font_, left, font_ * 2), towards,
                            p->fontMetrics().elidedText(possible ? use.text + "?" : use.text, Qt::ElideRight, int(left)));
            }
        }
        p->setPen(Dim);
        setFontSize(p, std::min(font_ * .85, pitch_ * .62));
        p->drawText(before ? up : low, Qt::AlignVCenter | (before ? Qt::AlignLeft : Qt::AlignRight), pin.number);
        p->restore();
    }
}
