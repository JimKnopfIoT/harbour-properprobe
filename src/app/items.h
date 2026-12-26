// SPDX-FileCopyrightText: 2026 JimKnopfIoT
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once
#include "package.h"
#include "session.h"

#include <QQuickPaintedItem>

// The recorded levels over time. Scrolls and zooms itself, so that only the
// visible part is ever painted.
class WaveItem : public QQuickPaintedItem {
    Q_OBJECT
    Q_PROPERTY(QObject *probe READ probe WRITE setProbe NOTIFY viewChanged)
    Q_PROPERTY(double fontSize MEMBER font_ NOTIFY viewChanged)
    Q_PROPERTY(double rowHeight MEMBER row_ NOTIFY viewChanged)
    Q_PROPERTY(int pin MEMBER pin_ NOTIFY viewChanged) // only this one, -1: all selected
    Q_PROPERTY(double span READ span WRITE setSpan NOTIFY viewChanged) // visible seconds
    Q_PROPERTY(int row READ row NOTIFY viewChanged) // where cursor A was set, -1: none
    Q_PROPERTY(bool follow READ follow WRITE setFollow NOTIFY viewChanged)
    Q_PROPERTY(double cursorA READ cursorA NOTIFY viewChanged) // < 0: none
    Q_PROPERTY(double cursorB READ cursorB NOTIFY viewChanged)
public:
    explicit WaveItem(QQuickItem *parent = nullptr);
    QObject *probe() const { return probe_; }
    void setProbe(QObject *p);
    double span() const { return span_; }
    void setSpan(double s);
    int row() const { return chosen_; }
    bool follow() const { return follow_; }
    void setFollow(bool on);
    double cursorA() const { return a_; }
    double cursorB() const { return b_; }
    Q_INVOKABLE void zoom(double factor, double x);
    Q_INVOKABLE void pan(double dx, double dy);
    Q_INVOKABLE void fit();
    void showRange(double from, double to);
    Q_INVOKABLE void placeCursor(double x, double y, bool second); // snaps to edges
    Q_INVOKABLE void clearCursors();
    // Moves cursor A to the next or previous edge, of the chosen row or of all.
    Q_INVOKABLE bool jumpEdge(bool forward);
    Q_INVOKABLE void goTo(double t);
    Q_INVOKABLE int nameAt(double x, double y) const; // row in Session::waves() whose name is there, or -1
    // Everything a model row has, by the names of its roles, and its number.
    Q_INVOKABLE QVariantMap rowInfo(int row) const;
    void paint(QPainter *p) override;
signals:
    void viewChanged();

private:
    double axis() const { return font_ * 2; }
    double toX(double t) const { return (t - start_) / span_ * width(); }
    double toTime(double x) const { return start_ + x / width() * span_; }
    void onTick();
    void limitScroll();
    // A pin with input and output is one line here, coloured by who drives it.
    struct Line {
        int row, pin; // in Session::waves(), -1 if only a pin is shown; -1 for a bus
    };
    std::vector<Line> lines() const;
    std::vector<int> tracks(const Line &l) const;
    void paintTrace(QPainter *p, int pin, double hi, double lo);
    void paintBus(QPainter *p, const Line &l, double hi, double lo);

    Session *probe_ = nullptr;
    double font_ = 20, row_ = 80, start_ = 0, span_ = 5, scroll_ = 0, a_ = -1, b_ = -1;
    bool follow_ = true;
    int pin_ = -1, chosen_ = -1;
};

// The chip from above, every pin in the colour of its level.
class PackageItem : public QQuickPaintedItem {
    Q_OBJECT
    Q_PROPERTY(QObject *probe READ probe WRITE setProbe NOTIFY changed)
    Q_PROPERTY(int device READ device WRITE setDevice NOTIFY changed)
    Q_PROPERTY(double fontSize MEMBER font_ NOTIFY changed)
    Q_PROPERTY(bool usable READ usable NOTIFY changed)
    Q_PROPERTY(QVariantMap selected READ selected NOTIFY selectedChanged) // empty: none
public:
    explicit PackageItem(QQuickItem *parent = nullptr);
    QObject *probe() const { return probe_; }
    void setProbe(QObject *p);
    int device() const { return device_; }
    void setDevice(int d);
    bool usable() const { return layout_.perSide > 0; }
    QVariantMap selected() const;
    Q_INVOKABLE void tap(double x, double y);
    Q_INVOKABLE void select(const QString &number);
    Q_INVOKABLE void zoom(double factor, double x, double y);
    Q_INVOKABLE void pan(double dx, double dy);
    Q_INVOKABLE void fit();
    void paint(QPainter *p) override;
signals:
    void changed();
    void selectedChanged();

protected:
    void geometryChanged(const QRectF &now, const QRectF &before) override;

private:
    void rebuild();
    void arrange();
    bool measure(); // whether a text outside has become longer
    void limitPan();

    Session *probe_ = nullptr;
    int device_ = 0, selected_ = -1, ticks_ = 0;
    std::vector<PackagePin> pins_;
    properprobe::PackageLayout layout_;
    std::vector<QRectF> rects_; // without zoom
    QRectF body_;
    double room_[4] = {}; // for the texts at the left, right, top and bottom
    double font_ = 20, pitch_ = 0, zoom_ = 1;
    QPointF offset_;
};
