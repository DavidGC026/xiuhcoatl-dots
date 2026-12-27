// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QStringList>

class QGuiApplication;
int runCapture(QGuiApplication& app);
int recordWindow(const QStringList& args);
