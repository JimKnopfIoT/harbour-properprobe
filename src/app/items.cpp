// SPDX-FileCopyrightText: 2026 JimKnopfIoT
// SPDX-License-Identifier: GPL-3.0-or-later

#include "items.h"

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

void WaveItem::setProbe(QObject *o)
{
    Probe *p = qobject_cast<Probe *>(o);
    if (!p || p == probe_)
        return;
    probe_ = p;
    connect(p, &Probe::ticked, this, &WaveItem::onTick);
    connect(p, &Probe::wavesChanged, this, [this] {
        limitScroll();
        update();
    });
    connect(p, &Probe::cleared, this, [this] {
        start_ = 0;
        follow_ = true;
        clearCursors();
    });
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

std::vector<int> WaveItem::rows() const
{
    if (!probe_)
        return {};
    if (pin_ < 0)
        return probe_->waves();
    return pin_ < probe_->pinCount() ? std::vector<int>{pin_} : std::vector<int>();
}

void WaveItem::limitScroll()
{
    const double all = double(rows().size()) * row_;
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

void WaveItem::fit()
{
    if (!probe_ || probe_->capture().empty())
        return;
    const double from = probe_->capture().begin(), len = std::max(probe_->capture().end() - from, 1e-3);
    follow_ = false;
    span_ = len * 1.04;
    start_ = from - len * .02;
    emit viewChanged();
}

int WaveItem::nameAt(double x, double y) const
{
    const std::vector<int> pins = rows();
    const double inside = y - axis() + scroll_;
    const int row = int(inside / row_);
    if (y < axis() || row >= int(pins.size()) || inside - row * row_ > font_ * 1.7 || x > width() * .7)
        return -1;
    return pins[size_t(row)];
}

void WaveItem::placeCursor(double x, double y, bool second)
{
    if (!probe_ || width() <= 0)
        return;
    double t = toTime(x);
    const std::vector<int> pins = rows();
    const int row = int((y - axis() + scroll_) / row_);
    if (y > axis() && row < int(pins.size())) {
        const int track = probe_->track(pins[size_t(row)]);
        const auto &c = probe_->capture().tracks()[size_t(track)].changes;
        const long i = probe_->capture().find(track, t);
        double best = font_ * 1.5;
        for (long k : {i, i + 1})
            if (k >= 0 && k < long(c.size())) {
                const double d = std::abs(toX(c[size_t(k)].time) - x);
                if (d < best) {
                    best = d;
                    t = c[size_t(k)].time;
                }
            }
    }
    (second ? b_ : a_) = std::max(t, 0.0);
    emit viewChanged();
}

void WaveItem::clearCursors()
{
    a_ = b_ = -1;
    emit viewChanged();
}

// Green while something outside sets the level, orange while the chip drives it.
void WaveItem::paintTrace(QPainter *p, int pin, double hi, double lo)
{
    const Capture &cap = probe_->capture();
    const PinEntry &e = probe_->pin(pin);
    const int track = probe_->track(pin);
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
    const std::vector<int> pins = rows();
    for (int r = std::max(0, int(scroll_ / row_)); r < int(pins.size()); ++r) {
        const double top = top0 + r * row_ - scroll_;
        if (top > h)
            break;
        const int pin = pins[size_t(r)];
        p->setPen(QColor(255, 255, 255, 16));
        p->drawLine(QPointF(0, top + row_ - .5), QPointF(w, top + row_ - .5));
        paintTrace(p, pin, top + font_ * 1.6, top + row_ - font_ * .5);
        const Level l = a_ >= 0 ? probe_->capture().at(probe_->track(pin), a_) : probe_->level(pin);
        const QColor c = l == Level::Gap ? Red : probe_->driven(pin) ? Orange : Green;
        const QRectF label(font_ * .4, top + font_ * .15, w - font_ * .8, font_ * 1.35);
        p->setPen(Qt::white);
        p->drawText(label, Qt::AlignLeft | Qt::AlignVCenter, probe_->pin(pin).name() + (pin_ < 0 ? " ›" : ""));
        const QString function = probe_->signalName(pin);
        if (!function.isEmpty()) {
            p->setPen(Blue);
            p->drawText(label.adjusted(p->fontMetrics().width(probe_->pin(pin).name() + " ›  "), 0, 0, 0),
                        Qt::AlignLeft | Qt::AlignVCenter, function);
        }
        p->setPen(c);
        p->drawText(label, Qt::AlignRight | Qt::AlignVCenter, l == Level::Gap ? "?" : isHigh(l) ? "1" : isLow(l) ? "0" : "Z");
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
    cursor(b_, Violet, "B");
    cursor(a_, Blue, "A");
}

PackageItem::PackageItem(QQuickItem *parent) : QQuickPaintedItem(parent)
{
    setAntialiasing(true);
    connect(this, &PackageItem::changed, this, [this] { arrange(); });
}

void PackageItem::setProbe(QObject *o)
{
    Probe *p = qobject_cast<Probe *>(o);
    if (!p || p == probe_)
        return;
    probe_ = p;
    connect(p, &Probe::devicesChanged, this, &PackageItem::rebuild);
    connect(p, &Probe::ticked, this, [this] {
        if (isVisible() && ++ticks_ % 2 == 0) {
            update();
            if (selected_ >= 0)
                emit selectedChanged();
        }
    });
    connect(p, &Probe::wavesChanged, this, [this] {
        update();
        emit selectedChanged();
    });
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
    selected_ = -1;
    if (probe_) {
        pins_ = probe_->packagePins(device_);
        layout_ = probe_->layout(device_, pins_);
    }
    emit changed();
    emit selectedChanged();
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
        const double tall = dual ? h - font_ * 2 : std::max(font_ * 8, std::min(w, h) - font_ * 14);
        const double wide = dual ? std::min(tall, w * .4) : tall;
        pitch_ = tall * .94 / n;
        body_ = QRectF((w - wide) / 2, (h - tall) / 2, wide, tall);
    }
    const double thick = pitch_ * .62;
    const auto offset = [&](int at) { return body_.height() * .03 + at * pitch_ + pitch_ * .19; };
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
        m["input"] = e.inTrack < 0 ? QString("–") : !e.known ? QString("?") : *e.state.input ? QString("1") : QString("0");
        m["output"] = e.outTrack < 0 ? QString("–") : e.known ? QString::fromUtf8(toString(e.state.output)) : QString("?");
        m["changes"] = double(probe_->changes(p.entry));
        m["wave"] = probe_->hasWave(p.entry);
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
            const Level l = probe_->level(pin.entry);
            edge = l == Level::Gap ? Red : isHigh(l) || isLow(l) ? (probe_->driven(pin.entry) ? Orange : Green) : Blue;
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
        if (chosen || (pin.entry >= 0 && probe_->hasWave(pin.entry))) {
            p->setPen(QPen(chosen ? QColor(Qt::white) : Violet, line * 1.5));
            p->setBrush(Qt::NoBrush);
            shape(r.adjusted(-line * 2, -line * 2, line * 2, line * 2));
        }

        const QColor text = chosen ? Blue : pin.entry >= 0 ? QColor(Qt::white) : Grey;
        if (side == PackagePlace::Ball || side == PackagePlace::Center) {
            setFontSize(p, std::min(font_, side == PackagePlace::Ball ? pitch_ * .2 : font_));
            p->setPen(side == PackagePlace::Ball && fill.alpha() > 200 ? QColor("#0d0e12") : text);
            p->drawText(r, Qt::AlignCenter, p->fontMetrics().elidedText(pin.port, Qt::ElideRight, int(r.width())));
            continue;
        }
        // Number inside, name outside; turned by 90 degrees at the top and bottom
        const bool upright = side == PackagePlace::Top || side == PackagePlace::Bottom;
        const bool before = side == PackagePlace::Left || side == PackagePlace::Bottom; // the name ends at the pin
        p->save();
        p->translate(r.center());
        if (upright)
            p->rotate(-90);
        const double gap = font_ * .4 + font_ * .3, len = font_ * 6;
        const QRectF low(-gap - len, -font_, len, font_ * 2), up(gap, -font_, len, font_ * 2);
        setFontSize(p, std::min(font_, pitch_ * .8));
        p->setPen(text);
        p->drawText(before ? low : up, Qt::AlignVCenter | (before ? Qt::AlignRight : Qt::AlignLeft),
                    p->fontMetrics().elidedText(pin.port, Qt::ElideRight, int(len)));
        p->setPen(Dim);
        setFontSize(p, std::min(font_ * .85, pitch_ * .7));
        p->drawText(before ? up : low, Qt::AlignVCenter | (before ? Qt::AlignLeft : Qt::AlignRight), pin.number);
        p->restore();
    }
}
